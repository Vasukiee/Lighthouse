class_name RunController
extends RefCounted
## Le fasi della partita e le azioni permesse in ognuna. Salva dopo ogni azione riuscita.
## Le azioni restituiscono false, senza effetti, se non sono permesse: un doppio tocco vale una volta.

## Dopo ogni cambiamento, a salvataggio già fatto.
signal changed
## Un obiettivo appena riuscito, già scritto nel profilo. Parte anche a metà combattimento.
signal achieved(id: StringName)

## Ogni quanti passi di combattimento si cercano obiettivi: un quarto di secondo di gioco.
## Olio e Occhi avuti in tutto da chi arriva al primo boss senza saltare round, e al secondo.
const EARNED_BY_BOSS: Array[Vector2i] = [Vector2i(171, 50), Vector2i(387, 136)]
const CHECK_TICKS := 5

const ARTIFACT := &"artifact"

## null se non c'è una partita.
var state: RunState
## C'è solo in fase combat. Lo fa avanzare chi lo usa, fino a `finished`.
var combat: Combat

## Lo stato ad "Accendi" e ciò che il giocatore ha fatto da allora: acquisti {tick, id}, ordini
## {tick, kind, ...}, vedi Orders, e l'uso dell'artefatto {tick, kind = ARTIFACT}. Bastano a rifare il combattimento in corso.
var _at_ignite := {}
var _actions: Array[Dictionary] = []
## Il profilo com'era all'inizio di questo combattimento o all'ultimo obiettivo, {} se non si è ancora letto.
var _known_profile := {}
## Il passo in cui si sono cercati obiettivi l'ultima volta.
var _checked_tick := 0
## Vero se si è già scritto che in questo duello si sono aperti gli occhi.
var _meeting_written := false

var _store: SaveStore


## Senza `store` non si salva nulla.
func _init(store: SaveStore = null) -> void:
	_store = store


## `night` e `aid` come in RunState. Se la squadra possibile è una sola si comincia già dalla sua carta. Prende il
## posto della partita in corso dello stesso tipo, libera, notte o mappa: le altre restano su disco com'è.
@warning_ignore("shadowed_global_identifier")
func start(seed: int, night := 0, aid := false) -> void:
	var next := RunState.new_run(seed, night, aid)
	_record_abandoned(next.kind())
	state = next
	if _store != null and night == 0:
		var profile := _store.profile()
		Nemeses.prepare(state, profile)
		state.unlocked = Maps.unlocked(profile)
	if Maps.lent(night) in Db.ids(&"artefatti"):
		# In mano dal primo round. Non è tra quelli già proposti: se lo si lascia, il mare può riportarlo.
		state.artifact = Maps.lent(night)
	combat = null
	var teams := Nights.teams(night)
	if teams.size() == 1:
		state.char_order.assign(teams[0])
		_enter_character()
	_commit()
	_forget_counted()


## Comincia subito il duello con una Nemesi già battuta: il suo eroe da solo, senza carte né potenziamenti. Prende il
## posto della rivincita o della Veglia in corso. Falso se nel profilo non è battuta.
@warning_ignore("shadowed_global_identifier")
func start_rematch(seed: int, id: StringName) -> bool:
	var profile := _store.profile() if _store != null else {}
	if profile.is_empty() or not Vigil.can_face(id, profile):
		return false
	var next := RunState.new_run(seed)
	Vigil.prepare(next, profile, id)
	_begin_vigil_duel(next, profile)
	return true


## Lo stesso con tutte di fila, nell'ordine dato. Falso se non sono state battute tutte.
@warning_ignore("shadowed_global_identifier")
func start_vigil(seed: int, order: Array[StringName]) -> bool:
	var profile := _store.profile() if _store != null else {}
	if profile.is_empty() or not Vigil.is_open(profile) or not Vigil.is_order(order):
		return false
	var next := RunState.new_run(seed)
	Vigil.prepare(next, profile, order[0], order)
	_begin_vigil_duel(next, profile)
	return true


func _begin_vigil_duel(next: RunState, profile: Dictionary) -> void:
	state = next
	_store.save_profile(profile)
	combat = null
	_begin_duel()


## Riprende la partita salvata di quel tipo, vedi RunState.Kind. Un combattimento interrotto riprende dal passo salvato.
func resume(kind: int = RunState.Kind.FREE) -> bool:
	var saved := _store.load_run(kind) if _store != null else {}
	if saved.is_empty():
		return false
	# La verifica del file ha già rifatto il combattimento: si continua da lì.
	var rebuilt := _store.take_rebuilt(kind)
	if rebuilt != null:
		_adopt(rebuilt)
	elif not restore(saved):
		return false
	changed.emit()
	return true


## Ricrea la partita da un salvataggio, senza salvare né avvisare. Un combattimento si rifà da
## "Accendi", con gli stessi acquisti e ordini negli stessi passi, fino a quello raggiunto. Dopo un
## bilanciamento può andare in un altro modo: se un'azione non torna più, o se il faro cade prima di quel passo,
## il round riparte da "Accendi", con tutto ciò che si aveva allora.
## Falso se un'azione è scritta male o non è di chi combatte: quella nessuno può averla fatta.
func restore(saved: Dictionary) -> bool:
	state = RunState.from_dict(saved)
	combat = null
	if state.phase != &"combat":
		return true
	_begin_combat()
	# Senza questa voce il combattimento comincia da capo.
	var fight: Dictionary = saved.get("fight", {tick = 0, purchases = []})
	combat.record_events = false
	for action: Dictionary in fight.purchases:
		if not _is_known(action):
			return false
	for action: Dictionary in fight.purchases:
		_advance_to(action.tick)
		if combat.finished or not _do_again(action):
			_restart(saved)
			return true
		_actions.append(action)
	# Se con valori cambiati il round si vince prima, si riprende dalla sua fine.
	_advance_to(fight.tick)
	if combat.finished and not combat.won:
		_restart(saved)
	combat.record_events = true
	return true


## Salva il passo raggiunto in combattimento. Le altre fasi si salvano già a ogni azione.
func save_fight() -> void:
	if _store != null and _in_phase(&"combat") and not combat.finished:
		_store.save_run(_saved())


## `ids`: la squadra, nell'ordine in cui combatte. Vedi Nights.is_team().
func choose_order(ids: Array[StringName]) -> bool:
	if not _in_phase(&"order") or not Nights.is_team(ids, state.night):
		return false
	# Senza profilo, nelle prove, ci sono tutti.
	if _store != null and ids.any(Db.is_late):
		var late := Campaign.late_heroes(_store.profile())
		if ids.any(func(id: StringName) -> bool: return Db.is_late(id) and id not in late):
			return false
	state.char_order = ids.duplicate()
	if _store != null and state.kind() == RunState.Kind.FREE and state.sea.counts:
		state.sea.seen = SeaMood.eyes(_store.profile().mare.wins, ids)
	_enter_character()
	_commit()
	return true


func choose_card(id: StringName) -> bool:
	if not _in_phase(&"card") or not Deck.take(state, id):
		return false
	_begin_prep()
	_commit()
	return true


## Cambia le carte proposte, una volta per partita: vedi Deck.redraw().
func redraw_cards() -> bool:
	if not _in_phase(&"card") or not Deck.redraw(state):
		return false
	_commit()
	return true


## Prende uno degli artefatti portati dal mare, o con &"" tiene quello che ha. Finché non si sceglie non si può
## fare altro.
func choose_artifact(id: StringName) -> bool:
	if not _in_phase(&"prep") or not Artifacts.take(state, id):
		return false
	_commit()
	return true


## Compra un livello, del faro o dell'eroe attivo, in preparazione e finché si combatte.
## `from_level` è il livello che il giocatore vede.
func buy(id: StringName, from_level: int) -> bool:
	var fighting := _in_phase(&"combat") and not combat.finished
	if not (_is_preparing() or fighting) or (id not in state.upgrades and id not in state.hero_upgrades) \
			or state.upgrade_level(id) != from_level or not _purchase(id):
		return false
	if fighting:
		_actions.append({tick = combat.tick, id = id})
	_commit()
	return true


## Dà un ordine all'eroe attivo, vedi Orders: vale dal prossimo passo. Non si scrive subito su disco: ci
## arriva con il prossimo acquisto, la pausa o l'uscita. `changed` non parte.
func give_order(order: Dictionary) -> bool:
	if not _in_phase(&"combat") or combat.finished or not Orders.is_possible(order, state.active()) \
			or not combat.attacks.can_obey(order):
		return false
	combat.attacks.obey(order)
	_actions.append({tick = combat.tick}.merged(order))
	return true


## Usa l'artefatto, una volta per round: vale dal prossimo passo. Se adesso non farebbe nulla resta pronto.
func use_artifact() -> bool:
	if not _in_phase(&"combat") or combat.finished or not combat.use_artifact():
		return false
	_actions.append({tick = combat.tick, kind = ARTIFACT})
	_commit()
	return true


## Vero se in combattimento l'eroe segue un ordine, e non fa tutto da solo.
func has_order() -> bool:
	return _in_phase(&"combat") and combat.attacks.has_order()


## Sceglie la luce, una di quelle permesse adesso.
func set_light(mode: StringName) -> bool:
	if not _is_preparing() or mode not in state.lights_now():
		return false
	state.light_mode = mode
	_commit()
	return true


## Sceglie quale delle due ondate attirare, dove si può: la pesante o la leggera.
func choose_wave(heavy: bool) -> bool:
	if not _is_preparing() or not Maps.has_two_waves(state):
		return false
	state.map.heavy = heavy
	_commit()
	return true


## Apre una delle navi al largo, dove ci sono: una per preparazione, senza ripensamenti. `index` come in Ships.offered().
func open_ship(index: int) -> bool:
	if not _is_preparing() or not Ships.open(state, index):
		return false
	_commit()
	return true


## Comincia il combattimento.
func ignite() -> bool:
	if not _is_preparing():
		return false
	OilLamp.light_up(state)
	state.phase = &"combat"
	Nemeses.decide(state)
	# Ogni round comincia in automatico. Non in _begin_combat(): un combattimento salvato si rifà da ciò che aveva.
	state.standing_order = {}
	_begin_combat()
	_commit()
	return true


## Assegna gli obiettivi riusciti fin qui nel combattimento in corso. Va chiamata mentre lo si fa avanzare:
## legge e scrive su disco solo quando ce n'è uno nuovo. Ciò che sfugge tra un controllo e l'altro resta
## annotato in Combat, e lo trova il controllo dopo o la fine del round.
func check_achievements() -> void:
	if _store == null or not _in_phase(&"combat") or state.is_vigil() or combat.tick < _checked_tick + CHECK_TICKS:
		return
	_checked_tick = combat.tick
	_write_meeting()
	if _known_profile.is_empty():
		_known_profile = _store.profile()
	# Su una copia: il bestiario si scrive solo a combattimento finito.
	var trial := _known_profile.duplicate(true)
	Bestiary.record(trial, combat.tally, state.seed, state.round, state.kind())
	var fresh := Achievements.record_fight(trial, combat)
	if fresh.is_empty():
		return
	# Si rilegge: intanto le impostazioni possono essere cambiate.
	_known_profile = _store.profile()
	Achievements.award(_known_profile, fresh, state.seed)
	_store.save_profile(_known_profile)
	_announce(fresh)


## Chiude un combattimento finito: passa al round successivo o termina la partita. Se invece al posto del boss c'è
## una Nemesi comincia il duello: la fase resta combat, e `combat` è un Duel. Chi lo perde ha superato il round lo stesso.
func finish_combat() -> bool:
	if not _in_phase(&"combat") or not combat.finished:
		return false
	var duel := combat as Duel
	if duel == null and combat.won and Nemeses.is_coming(state):
		_begin_duel()
		return true
	if state.is_vigil():
		_finish_vigil_duel()
		return true
	var won := combat.won or duel != null
	if duel != null:
		_settle_duel(duel)
	if won:
		state.lights_used.append(state.light_mode)
		if state.map.heavy:
			state.map.heavies.append(state.round)
		FalseEyes.learn(state, combat.tally)
	# Prima di annotare: una notte finita va nel profilo insieme al suo ultimo combattimento.
	if not won:
		state.phase = &"lost"
	elif state.is_last_round():
		state.phase = &"won"
	var recorded := _record_fight(self, true)
	if duel != null and not recorded:
		state.nemeses.outcome = &"won" if duel.won else &"lost"
	combat = null
	if not won:
		_end(recorded)
		return true
	if _has_normal_boss(state):
		state.nemeses.bosses += 1
	_add_round_oil()
	_repair()
	if state.phase == &"won":
		_end(recorded)
		return true
	state.round += 1
	# Senza scegliere arriva la leggera.
	state.map.heavy = false
	OilLamp.restore_choice(state)
	# Chi non sceglie si ritrova la più larga tra quelle che può accendere.
	if state.light_mode not in state.lights_now():
		state.light_mode = state.lights_now()[-1]
	if (state.round - 1) % Db.rules().partita.round_per_blocco == 0:
		_enter_character()
	else:
		_begin_prep()
		Artifacts.offer(state)
	_commit()
	return true


## Vinto un duello della Veglia comincia il prossimo, con la salute rimasta. Finito l'ultimo, o perso uno, è finita.
func _finish_vigil_duel() -> void:
	var profile := _store.profile()
	if combat.won and Vigil.has_next(state):
		_begin_vigil_duel(Vigil.next(state, profile), profile)
		return
	state.phase = &"won" if combat.won else &"lost"
	combat = null
	var recorded := true
	if state.phase == &"won" and not state.vigil.order.is_empty():
		Vigil.record_done(profile, state)
		recorded = _store.save_profile(profile)
	_end(recorded)


## Per le prove: dalla preparazione di una partita libera comincia subito il duello di chi combatte, in qualunque round.
func skip_to_duel() -> bool:
	if not _is_preparing() or state.night != 0:
		return false
	_hide_from_sea()
	state.phase = &"combat"
	state.nemeses.round = state.round
	_begin_duel()
	return true


## Per le prove: dalla prima preparazione di una partita libera si arriva a quella del primo boss, che è quello chiesto,
## con ciò che si è guadagnato fin lì ancora da spendere e uno degli artefatti portati dal mare. In questa partita non
## arrivano Nemesi. Chi non può arrivare per primo è il secondo: allora combatte lo stesso eroe, con la sua carta.
func skip_to_boss(boss: StringName) -> bool:
	if not _is_preparing() or state.night != 0 or state.round != 1:
		return false
	_hide_from_sea()
	var block := 0 if Db.boss(boss).get("mai_prima_del_round", 0) <= Db.rules().partita.round_per_blocco else 1
	state.boss_order.erase(boss)
	state.boss_order.insert(block, boss)
	state.boss_order.resize(state.total_rounds() / Db.rules().partita.round_per_blocco)
	state.char_order.insert(block, state.char_order.pop_front())
	state.nemeses.rolls.fill(1.0)
	state.oil = EARNED_BY_BOSS[block].x
	state.eyes = EARNED_BY_BOSS[block].y
	state.round = Db.rules().artefatti.ai_round[block]
	Artifacts.offer(state)
	Artifacts.take(state, state.offered_artifacts[0])
	state.round = Db.rules().partita.round_per_blocco * (block + 1)
	_commit()
	return true


## Una partita di prova, che salta dei round: il mare non la guarda e non se la ricorda.
func _hide_from_sea() -> void:
	state.sea = {seen = 0, counts = false}


## Il tema musicale di questo duello, da 1 a Nemeses.THEMES.
func duel_theme() -> int:
	if state.is_vigil():
		return state.vigil.theme
	return Nemeses.theme(_store.profile() if _store != null else {nemesi = Nemeses.read({})}, state.seed)


## Muore l'ultimo nemico del round e la Nemesi è ancora al buio: il duello è un combattimento nuovo, che si salva da qui.
func _begin_duel() -> void:
	if combat != null:
		# Prima il profilo, come a fine round: se l'app si chiude nel mezzo si rifà la fine del combattimento.
		# Se non si scrive il conto lo tiene la partita: da qui il round non si rifà più.
		if not _record_fight(self):
			state.nemeses.tally = combat.tally.duplicate(true)
		state.nemeses.artifact_used = combat.artifact_used
	state.duel = Db.nemesis_of(state.active())
	state.standing_order = {}
	_begin_combat()
	_commit()


## Ciò che un duello finito lascia al faro. Chi l'ha perso riparte con una parte della salute, prima che si guardino
## gli obiettivi e che il faro si ripari.
func _settle_duel(duel: Duel) -> void:
	state.duel = &""
	if duel.won:
		state.oil += Db.duel_rules().olio
		state.eyes += Db.duel_rules().valore_occhi
	else:
		state.hp = Db.duel_rules().salute_dopo_sconfitta * state.max_hp()


## Appena si aprono gli occhi lo si scrive nel profilo e si salva il duello: chi chiude l'app ricomincia da lì, e chi
## lascia la partita l'ha incontrata.
func _write_meeting() -> void:
	if _meeting_written or not combat is Duel or not (combat as Duel).is_open():
		return
	_meeting_written = true
	var profile := _store.profile()
	var met := Nemeses.record_meeting(profile, state.duel)
	if (Nemeses.record_theme(profile, state.seed) or met) and _store.save_profile(profile):
		_known_profile = profile
	save_fight()


func _adopt(other: RunController) -> void:
	state = other.state
	combat = other.combat
	_at_ignite = other._at_ignite
	_actions = other._actions
	_known_profile = {}
	_checked_tick = 0
	_meeting_written = false


func _in_phase(phase: StringName) -> bool:
	return state != null and state.phase == phase


## Falso anche in preparazione, finché c'è un artefatto da scegliere.
func _is_preparing() -> bool:
	return _in_phase(&"prep") and state.offered_artifacts.is_empty()


## La nave del patto si apre qui, prima di ogni scelta: ciò che ha dato si salva insieme alla fase nuova, e non arriva due volte.
func _begin_prep() -> void:
	state.phase = &"prep"
	Ships.receive_gift(state)


func _begin_combat() -> void:
	_at_ignite = state.to_dict()
	_actions = []
	_known_profile = {}
	_checked_tick = 0
	_meeting_written = false
	combat = _make_combat()


func _make_combat() -> Combat:
	return Combat.new(state, RoundGen.generate(state)) if state.duel == &"" else Duel.create(state)


## Rimette il combattimento di un salvataggio al momento di "Accendi".
func _restart(saved: Dictionary) -> void:
	push_warning("Round %d: il combattimento salvato non torna più, si riparte da \"Accendi\"." % state.round)
	state = RunState.from_dict(saved)
	_begin_combat()


func _advance_to(tick: int) -> void:
	while combat.tick < tick and not combat.finished:
		combat.step()


## Paga un livello e ne applica gli effetti immediati. Falso se è già al massimo, non si può pagare
## o è di un personaggio che non combatte.
func _purchase(id: StringName) -> bool:
	if not state.can_buy(id):
		return false
	var cost := state.upgrade_cost(id)
	if id in state.hero_upgrades:
		state.eyes -= cost
		state.hero_upgrades[id] += 1
		state.stats.upgrades_bought.append(id)
		return true
	state.oil -= cost
	state.upgrades[id] += 1
	state.stats.upgrades_bought.append(id)
	match id:
		&"mura":
			_heal(Db.upgrade(id).salute)
		&"lente" when combat != null:
			combat.refresh_light()
	return true


## Rifà un'azione salvata. Falso se nessuno l'avrebbe potuta fare.
func _do_again(action: Dictionary) -> bool:
	if "kind" not in action:
		return _purchase(action.id)
	if not is_same(action.kind, ARTIFACT):
		return _order_again(action)
	# Come per gli ordini: se con valori cambiati adesso non serve più, non fa nulla.
	combat.use_artifact()
	return true


## Ridà un ordine salvato. Se con valori cambiati il nemico indicato è già morto l'ordine non fa nulla. Falso se
## non è ancora comparso.
func _order_again(action: Dictionary) -> bool:
	var order := _order_in(action)
	if order.kind == &"target" and not combat.has_appeared(order.uid):
		return false
	combat.attacks.obey(order)
	return true


## Vero se un'azione salvata è scritta bene e chi combatte può farla: non dice se in quel momento si poteva.
func _is_known(action: Dictionary) -> bool:
	if "kind" not in action:
		return action.id in Nights.upgrades(state.night) if action.id in state.upgrades \
				else Db.hero_upgrade(action.id).eroe == state.active()
	if is_same(action.kind, ARTIFACT):
		return state.artifact != &"" and action.size() == 2
	return Orders.is_possible(_order_in(action), state.active())


static func _order_in(action: Dictionary) -> Dictionary:
	var order := action.duplicate()
	order.erase(&"tick")
	return order


func _commit() -> void:
	if _store != null:
		_store.save_run(_saved())
	changed.emit()


## Ciò che va nel file: in combattimento lo stato ad "Accendi" e la voce `fight`.
func _saved() -> Dictionary:
	if combat == null:
		return state.to_dict()
	return _at_ignite.merged({fight = {tick = combat.tick, purchases = _actions}})


## Entra un personaggio: carta, potenziamenti e ordini di chi esce decadono. Gli Occhi spesi per i potenziamenti
## tornano. Restano gli Occhi non spesi e l'ultima luce scelta.
func _enter_character() -> void:
	state.eyes_back = state.hero_upgrades_value()
	state.eyes += state.eyes_back
	state.lose_hero_upgrades()
	state.char_card = &""
	state.standing_order = {}
	Deck.offer(state)
	state.phase = &"card"


func _add_round_oil() -> void:
	if state.debt_rounds > 0:
		state.debt_rounds -= 1
		return
	if Nights.rule(state.night, &"dispensa") != null:
		return
	state.oil += Db.rules().olio.fine_round + Db.upgrade(&"riserva").olio * state.upgrades[&"riserva"]
	if state.has_card(&"falo"):
		state.oil += Db.card(&"falo").olio


func _repair() -> void:
	if not state.has_card(&"olio_nero"):
		_heal(Db.rules().faro.recupero + Db.upgrade(&"riparazione").salute * state.upgrades[&"riparazione"])


func _heal(amount: float) -> void:
	state.hp = minf(state.max_hp(), state.hp + amount)


## Scrive nel profilo chi si è visto e ucciso in un combattimento, gli obiettivi riusciti e, se è finita, la notte.
## `closed`: vero se il round finisce qui, e non perché lo si abbandona. Tutto in una scrittura sola, e prima di
## salvare o cancellare la partita: se l'app si chiude nel mezzo il round si rifà, e il profilo sa di averlo già
## contato. Falso se il profilo non si è potuto scrivere.
func _record_fight(fight: RunController, closed := false) -> bool:
	if _store == null:
		return true
	var c := fight.combat
	var profile := _store.profile()
	Nemeses.record_unwritten(profile, c.state)
	Bestiary.record(profile, c.tally, c.state.seed, c.state.round, c.state.kind())
	var fresh := Achievements.record_fight(profile, c)
	var duel := c as Duel
	if duel != null and closed:
		Nemeses.record_end(profile, duel.nemesis, duel.won)
	elif duel != null and duel.is_open():
		Nemeses.record_meeting(profile, duel.nemesis)
	elif closed and _has_normal_boss(c.state):
		Nemeses.record_boss(profile, c.state.seed, c.state.round)
	if closed and (c.won or duel != null):
		fresh += Achievements.record_round(profile, c)
		# Una notte vinta non è una partita vinta.
		if c.state.night == 0 and c.state.is_last_round():
			fresh += Achievements.record_run(profile, _summary(), c.state.seed)
	if closed and c.state.phase in [&"won", &"lost"]:
		match c.state.kind():
			RunState.Kind.NIGHT:
				Campaign.record_end(profile, c.state)
			RunState.Kind.MAP:
				Maps.record_end(profile, c.state)
			RunState.Kind.FREE:
				SeaMood.record_end(profile, c.state)
	if not _store.save_profile(profile):
		return false
	c.state.nemeses.tally = {}
	c.state.nemeses.outcome = &""
	_announce(fresh)
	return true


static func _has_normal_boss(s: RunState) -> bool:
	return s.night == 0 and RoundGen.is_boss_round(s.round) and not Nemeses.is_coming(s)


func _announce(ids: Array[StringName]) -> void:
	for id in ids:
		achieved.emit(id)


## Il combattimento che si sta per buttare via conta per il bestiario, anche se è solo sul disco. Se in memoria c'è
## una partita dell'altro tipo, quella non si butta. Tra un round e l'altro resta solo ciò che non si era potuto scrivere.
func _record_abandoned(kind: RunState.Kind) -> void:
	if combat != null and state.kind() == kind:
		_record_fight(self)
	elif _store != null:
		var data := _store.load_run(kind)
		if data.is_empty():
			return
		var saved := _store.take_rebuilt(kind)
		if saved != null:
			_record_fight(saved)
		elif Nemeses.has_unwritten(RunState.from_dict(data)):
			var profile := _store.profile()
			Nemeses.record_unwritten(profile, RunState.from_dict(data))
			_store.save_profile(profile)


## Comincia un'altra partita, che può avere lo stesso seme: né i suoi round né la sua fine sono già contati. I segni
## dell'altro tipo di partita restano. Va fatto dopo averla salvata: prima, chiudendo l'app, quella vecchia tornerebbe
## senza segni.
func _forget_counted() -> void:
	if _store == null:
		return
	var profile := _store.profile()
	var before := profile.duplicate(true)
	profile[Bestiary.mark(state.kind())] = {}
	match state.kind():
		RunState.Kind.NIGHT:
			profile.campagna.finita = Campaign.NO_SEED
		RunState.Kind.MAP:
			profile.mappe.last = {seed = Maps.NO_SEED, fresh = []}
		_:
			profile.nemesi.counted = {}
			profile.mare.last = SeaMood.NO_SEED
	if profile != before:
		_store.save_profile(profile)


## La partita è finita. Se nel profilo non c'è (`recorded` falso, come con il disco pieno) resta salvata: riprendendola
## se ne rifà l'ultimo round. Una notte non va nello storico: da lì si ricavano gli obiettivi di chi vince una partita
## libera. Prima lo storico: se l'app si chiude nel mezzo si rifà l'ultimo round, e la voce resta una.
func _end(recorded: bool) -> void:
	if _store != null and recorded:
		if state.kind() == RunState.Kind.FREE:
			_store.append_history(_summary())
		_store.clear_run(state.kind())
	changed.emit()


## La voce della partita nello storico.
func _summary() -> Dictionary:
	return {
		outcome = state.phase,
		order = state.char_order,
		cards = state.stats.cards_taken,
		lights = state.lights_used,
		stats = state.stats,
		seed = state.seed,
	}
