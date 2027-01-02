class_name Attacks
extends RefCounted
## Attacchi, abilità e crescita del personaggio attivo. Appartiene a un Combat, che lo fa avanzare.

## Chi, con la Nenia in campo, per il Cerusico sta per toccare il faro: a meno di tanti metri.
const AT_THE_DOOR_M := 1.5

## Colpi di seguito già dati al bersaglio di Fissare.
var focus_stacks := 0

## Chi corre o sbuca all'improvviso, per Passi in corsa.
const RUNNERS: Array[StringName] = [&"levriero", &"polena", &"falena"]

## Solo un riferimento debole: Combat possiede già questo oggetto, e un ciclo non si libera mai.
var _combat: WeakRef
## Tempo che manca al prossimo attacco e alla prossima Fossa.
var _attack_t := 0.0
var _fossa_t := 0.0
## Quanto dura la ricarica in corso, da quando la Fossa si è aperta l'ultima volta.
var _fossa_wait := 0.0
## Quanto manca a ogni amo per essere pronto, e quanto dura la sua ricarica.
var _hook_t: Array[float] = [0.0, 0.0]
var _hook_wait: Array[float] = [0.0, 0.0]
## L'uid dell'ultimo preso da ogni amo.
var _hooked: Array[int] = [0, 0]
## Chi il Pescatore sta colpendo, null se nessuno.
var _prey: Enemy
## Per quanti passi la lampada resta ancora spenta, quanto manca a poterla rispegnere e quanto dura quell'attesa.
var _lamp_off_ticks := 0
var _lamp_t := 0.0
var _lamp_wait := 0.0
## Vero se il giocatore ha chiesto di spegnerla.
var _lamp_asked := false
## uid di chi nel buio ha già preso il primo colpo (Passi nel fango), e quanti ci sono morti in questo round.
var _mired := {}
var _dead_in_dark := 0
## Dove il giocatore vuole la prossima Fossa, in metri dal faro. Vale per un passo solo: null se non l'ha chiesta.
var _fossa_at: Variant = null
## Il nemico che il giocatore ha detto di colpire, null se l'eroe sceglie da solo.
var _ordered: Enemy
## Il bersaglio di Fissare, null se non c'è.
var _focus: Enemy
## Bonus di Fissare conservato dai bersagli precedenti (Terzo occhio, Memoria).
var _kept_bonus := 0.0
## uid di chi ha già ricevuto un attacco (Faro puntato, Visioni).
var _already_hit := {}


func _init(c: Combat) -> void:
	_combat = weakref(c)


## Avanza di un passo: prima l'abilità, poi l'attacco.
func step() -> void:
	if _focus != null and not can_hit(_focus):
		_set_focus(null)
	if _ordered != null and not can_hit(_ordered):
		_ordered = null
	if _active_data().abilita.id == &"fossa":
		_step_fossa()
	elif _active_data().abilita.id == &"spegni":
		_step_lamp()
	for i in _hook_t.size():
		_hook_t[i] = maxf(0.0, _hook_t[i] - Combat.TICK)
	if _active_data().abilita.id == &"amo":
		_fish_alone()
	if _active_data().crescita.id == &"quiete" and _c().heart_calm and _c().has_appeared(1):
		_grow(_c().state.active(), Abilities.quiete_per_s(_c().state) * Combat.TICK)
	# Un tempo già a zero vuol dire che si aspettava un bersaglio.
	var was_waiting := _attack_t <= Combat.EPSILON
	_attack_t -= Combat.TICK
	if _attack_t > Combat.EPSILON:
		return
	var hit := targets()
	if _active_data().bersaglio == &"vicino_finche_muore":
		_prey = null if hit.is_empty() else hit[0]
	if hit.is_empty():
		_attack_t = 0.0
		return
	_attack_t = Combat.next_wait(_attack_t, 1.0 / attack_rate(), was_waiting)
	if _active_data().abilita.id == &"lama_di_luce":
		_c().most_in_line = maxi(_c().most_in_line, hit.size())
	var side_share: float = _side_card().get("quota_danno", 1.0)
	# Quanti sono in fila si conta prima: un colpo può uccidere anche gli altri.
	_attack(hit[0], hit.size())
	for e: Enemy in hit.slice(1):
		_attack(e, hit.size(), side_share)


## Esegue un ordine già controllato, vedi Orders: vale dal prossimo passo. Un nemico che non si può
## colpire non si può fissare, e l'ordine non fa nulla.
func obey(order: Dictionary) -> void:
	match order.kind:
		&"fossa":
			_c().state.standing_order = {kind = &"fossa"}
			_fossa_at = Vector2(order.x, order.y)
		&"target":
			_ordered = _hittable(order.uid)
		&"direction":
			_c().state.standing_order = {kind = &"direction", angle = order.angle}
		&"amo":
			_throw(order.uid)
		&"spegni":
			_lamp_asked = true
		&"auto":
			_c().state.standing_order = {}
			_c().state.hook_by_hand = false
			_fossa_at = null
			_ordered = null


## Vero se obbedire a quest'ordine cambierebbe qualcosa.
func can_obey(order: Dictionary) -> bool:
	match order.kind:
		&"target":
			return _hittable(order.uid) != null
		&"spegni":
			return lamp_ready()
		&"auto":
			return has_order()
	return true


## Vero se il giocatore comanda qualcosa, e l'eroe non fa tutto da solo.
func has_order() -> bool:
	return _ordered != null or not _c().state.standing_order.is_empty() or is_hook_by_hand()


## Vero se l'amo lo lancia solo chi gioca: da solo non pesca e non prende chi scatta.
func is_hook_by_hand() -> bool:
	return _active_data().abilita.id == &"amo" and _c().state.hook_by_hand


## Il nemico scelto dal giocatore, null se non c'è o non si può più colpire.
func ordered_target() -> Enemy:
	return _ordered if _ordered != null and can_hit(_ordered) else null


## Vero se al prossimo passo la Fossa si può aprire.
func fossa_ready() -> bool:
	return _fossa_t - Combat.TICK <= Combat.EPSILON


## Quanto è carica la Fossa: da 0, appena aperta, a 1.
func fossa_charge() -> float:
	return 1.0 if _fossa_wait <= 0.0 else clampf(1.0 - _fossa_t / _fossa_wait, 0.0, 1.0)


## Vero mentre il Cieco tiene spenta la lampada: la luce non c'è, e chi cammina torna indietro.
func is_lamp_off() -> bool:
	return _lamp_off_ticks > 0


## Vero se la lampada si può spegnere adesso.
func lamp_ready() -> bool:
	return not is_lamp_off() and _lamp_t <= Combat.EPSILON


## Quanto manca a poterla rispegnere: da 0, appena riaccesa, a 1.
func lamp_charge() -> float:
	return 1.0 if _lamp_wait <= 0.0 else clampf(1.0 - _lamp_t / _lamp_wait, 0.0, 1.0)


## Vero se un amo è pronto.
func hook_ready() -> bool:
	return _free_hook() >= 0


## Quanto è carico l'amo più vicino a essere pronto: da 0, appena lanciato, a 1.
func hook_charge() -> float:
	var best := 0.0
	for i in Abilities.hook_count(_c().state):
		best = maxf(best, 1.0 if _hook_wait[i] <= 0.0 else clampf(1.0 - _hook_t[i] / _hook_wait[i], 0.0, 1.0))
	return best


## Da chiamare quando una creatura scatta: per `window_s` secondi chi la prende la coglie in pieno. L'amo ci pensa da solo,
## se è pronto e non è manuale; chi sta per sparire nel buio lo prende anche manuale. Vero se la tiene: perché la prende adesso, o perché l'aveva già presa.
func snaps(e: Enemy, window_s := 0.0) -> bool:
	if not _c().attackers_enabled or _active_data().abilita.id != &"amo" or e.haul_t > Combat.EPSILON:
		return false
	e.snap_t = window_s
	if e.hook_t > Combat.EPSILON:
		_catch(e, _slot_of(e))
		return true
	var slot := _free_hook()
	if slot < 0 or not can_trap(e) or is_hook_by_hand() and not BossMoves.will_dive(e) or not e.is_boss and _is_last_kept():
		return false
	e.snap_t = maxf(window_s, Combat.TICK)
	_launch(slot, e)
	return true


## Moltiplicatore del danno per la somma di tutti i bonus, entro il limite.
func multiplier(bonus: float) -> float:
	return minf(Db.rules().limiti.moltiplicatore_colpo, 1.0 + bonus)


## Danno in più subìto da un nemico, entro il limite: 0.2 = +20%.
func vulnerability(e: Enemy) -> float:
	var total := 0.0
	if _c().is_marked(e):
		total += Abilities.passive_vulnerability(_c().state, &"veggente")
	if _synergy_on(&"fossa_luminosa") and (_c().is_stuck(e) or e.slow > 0.0):
		total += Db.card(&"fossa_luminosa").danno_subito
	if e.is_breathless:
		total += e.data.fiato.danno_subito
	if e.is_boss and _synergy_on(&"sangue_amaro") and e.hp < Db.card(&"sangue_amaro").sotto_salute * e.max_hp:
		total += Db.card(&"sangue_amaro").danno_subito
	if not e.is_boss and _synergy_on(&"sangue_nell_acqua") and e.hp < Db.card(&"sangue_nell_acqua").sotto_salute * e.max_hp:
		total += Db.card(&"sangue_nell_acqua").danno_subito
	if _c().is_in_dark(e) and _synergy_on(&"sguardo_cieco"):
		total += Db.card(&"sguardo_cieco").danno_subito
	if e.kind in RUNNERS and _synergy_on(&"passi_in_corsa"):
		total += Db.card(&"passi_in_corsa").danno_subito
	return minf(total, Db.rules().limiti.danno_subito)


## Quanto toglie in quei secondi chi combatte a un nemico solo, dovunque sia: con ciò che è suo sempre, senza la fascia,
## le carte e l'abilità. Un colpo può sempre andare a qualcun altro: non si conta.
func plain_damage(seconds: float) -> float:
	var state := _c().state
	var data := _active_data()
	var bonus := state.level_bonus() + Abilities.growth_damage(state, state.active()) + Abilities.hero_damage(state)
	return data.danno * multiplier(bonus) * maxf(1.0, seconds * data.colpi_s - 1.0)


## Attacchi al secondo.
func attack_rate() -> float:
	var data := _active_data()
	var bonus := 0.0
	if _has_card(&"vetro_incrinato"):
		bonus += Db.card(&"vetro_incrinato").bonus_velocita
	if _c().heart_empty and _synergy_on(&"marea_calma"):
		bonus += Db.card(&"marea_calma").bonus_velocita
	return data.colpi_s * (1.0 + bonus)


## Chi verrebbe colpito adesso, il bersaglio principale per primo.
func targets() -> Array[Enemy]:
	var data := _active_data()
	var result: Array[Enemy] = []
	var main: Enemy
	match data.bersaglio:
		&"piu_salute":
			main = _most_healthy()
		&"meno_salute":
			main = _least_healthy()
		&"bordo":
			main = _nearest_threat()
		&"vicino_finche_muore":
			main = _nearest_kept()
		&"buio":
			main = _nearest_heard()
		_:
			main = _nearest()
	if main == null:
		return result
	if "mezza_larghezza_m" in data:
		var order := _c().state.standing_order
		var line := _in_line(order.angle) if order.get("kind") == &"direction" else result
		return line if not line.is_empty() else _in_line(main.angle, main)
	result.append(main)
	if not _side_card().is_empty():
		var others := _c().enemies.filter(func(e: Enemy) -> bool: return e != main and can_hit(e))
		(_by_health if data.bersaglio == &"meno_salute" else _by_distance).call(others)
		result.append_array(others.slice(0, _side_card().nemici_extra))
	return result


## Bonus al danno di Fissare in questo momento: 0.3 = +30%. Zero se la Veggente non ha ancora colpito.
func focus_bonus() -> float:
	var ability: Dictionary = Db.character(&"veggente").abilita
	return minf(ability.bonus_max, _kept_bonus + Abilities.focus_per_hit(_c().state) * focus_stacks)


## Da chiamare quando un nemico muore, chiunque l'abbia ucciso: lo dice `source`.
func on_death(e: Enemy, source: StringName) -> void:
	var state := _c().state
	if _fills_bar(e):
		match _active_data().crescita.id:
			&"anime":
				_grow(state.active(), Abilities.anime_per_death(state))
			&"veglia":
				_grow(state.active(), Abilities.veglia_per_death(state))
			&"visioni" when e.uid in _already_hit:
				_grow(state.active(), Abilities.visioni_per_death(state))
			&"silenzio" when not e.has_risen:
				_grow(state.active(), Abilities.silence_per_death(state))
	if _triggers(&"nome_sulla_lapide", e) and _c().band_of(e) == &"cuore":
		for id: StringName in Db.card(&"nome_sulla_lapide").di:
			_grow(id, Db.card(&"nome_sulla_lapide").barra)
	if _synergy_on(&"cimitero_di_mare") and _c().is_stuck(e):
		for id: StringName in Db.card(&"cimitero_di_mare").di:
			_grow(id, Db.card(&"cimitero_di_mare").barra)
	if _pays_in_dark(e):
		_die_in_dark()
	_sew(e, source)
	if _triggers(&"epitaffio", e):
		_explode(e)


## Vero se la sua morte vale per le carte del buio. Chi la Nenia ha rialzato ha già pagato la prima volta, come per olio e
## Occhi, e non riempie nemmeno il Silenzio: se no basterebbe lasciarla cantare.
func _pays_in_dark(e: Enemy) -> bool:
	return not e.has_risen and _c().is_in_dark(e)


## Ciò che dà la morte di un nemico nel buio, oltre a riparare.
func _die_in_dark() -> void:
	if _synergy_on(&"sepolti_al_buio"):
		for id: StringName in Db.card(&"sepolti_al_buio").di:
			_grow(id, Db.card(&"sepolti_al_buio").barra)
	if _synergy_on(&"pesca_notturna"):
		_dead_in_dark += 1
		if _dead_in_dark % Db.card(&"pesca_notturna").ogni_uccisi == 0:
			_c().state.oil += Db.card(&"pesca_notturna").olio


## Ciò che la morte di un nemico ripara: la Sutura di chi l'ha ucciso, e le sincronie del Cerusico.
func _sew(e: Enemy, source: StringName) -> void:
	var state := _c().state
	var given := 0.0
	if source == state.active() and _active_data().abilita.id == &"sutura":
		given += _c().repair(Abilities.suture_repair(state), &"sutura", Abilities.suture_cap(state))
	if _synergy_on(&"terra_di_sutura") and _c().is_stuck(e):
		given += _c().repair(Db.card(&"terra_di_sutura").ripara, &"terra_di_sutura")
	if _triggers(&"diagnosi", e):
		given += _c().repair(Db.card(&"diagnosi").ripara, &"diagnosi")
	if _synergy_on(&"pescato_fresco") and _c().band_of(e) == &"bordo":
		given += _c().repair(Db.card(&"pescato_fresco").ripara, &"pescato_fresco")
	if _pays_in_dark(e) and _synergy_on(&"bende_nere"):
		given += _c().repair(Db.card(&"bende_nere").ripara, &"bende_nere")
	if given > 0.0:
		_c().emit_event({type = &"suture", uid = e.uid, amount = given})


## Vero se la sincronia vale per la morte di `e`: serve il Marchio o abbastanza colpi di seguito.
func _triggers(card: StringName, e: Enemy) -> bool:
	return _synergy_on(card) and (_c().is_marked(e) or e.hits_in_row >= Db.card(card).colpi_di_seguito)


## Danno fisso, senza bonus, a tutti quelli attorno, anche al buio. Può innescarne altre.
func _explode(source: Enemy) -> void:
	var card := Db.card(&"epitaffio")
	var center := Vector2.from_angle(source.angle) * source.r
	_c().emit_event({type = &"explosion", uid = source.uid})
	# filter() restituisce una copia: le morti tolgono nemici dall'elenco vero.
	for e: Enemy in _c().enemies.filter(func(other: Enemy) -> bool:
			return center.distance_to(Vector2.from_angle(other.angle) * other.r) <= card.raggio_m):
		_c().damage(e, card.danno, _c().state.active())


func _step_fossa() -> void:
	var was_waiting := _fossa_t <= Combat.EPSILON
	_fossa_t -= Combat.TICK
	var state := _c().state
	var by_hand: bool = state.standing_order.get("kind") == &"fossa"
	var at: Variant = _fossa_at
	_fossa_at = null
	if _fossa_t > Combat.EPSILON:
		if at != null:
			_c().emit_event({type = &"fossa_refused", uid = 0, why = &"recharge"})
		return
	var trapped: Array[Enemy] = []
	if not by_hand or at != null:
		trapped = _by_distance(_c().enemies.filter(can_trap), at if at != null else Vector2.ZERO) \
				.slice(0, Abilities.fossa_targets(state))
	if trapped.is_empty():
		_fossa_t = 0.0
		if at != null:
			_c().emit_event({type = &"fossa_refused", uid = 0, why = &"nobody"})
		return
	_fossa_wait = Abilities.fossa_wait_s(state)
	_fossa_t = Combat.next_wait(_fossa_t, _fossa_wait, was_waiting)
	var uids: Array[int] = []
	for e: Enemy in trapped:
		e.stun_t = maxf(e.stun_t, Abilities.fossa_duration_s(state, e.is_boss) + Abilities.longer_hold_s(state, e.is_boss))
		BossMoves.break_breath(_c(), e)
		uids.append(e.uid)
	if at != null:
		# Un tocco ne comanda una sola: aperta quella, le altre scattano da sole.
		state.standing_order = {}
		_c().most_in_fossa = maxi(_c().most_in_fossa, trapped.size())
	_c().emit_event({type = &"fossa", uid = 0, uids = uids})


## La lampada si spegne quando lo vuole chi gioca o, da sola, quando qualcuno arriva al faro.
func _step_lamp() -> void:
	var asked := _lamp_asked
	_lamp_asked = false
	if is_lamp_off():
		_lamp_off_ticks -= 1
		if not is_lamp_off():
			_c().emit_event({type = &"lamp_on", uid = 0})
		return
	_lamp_t = maxf(0.0, _lamp_t - Combat.TICK)
	if _lamp_t > Combat.EPSILON:
		return
	if not asked and not _c().enemies.any(func(e: Enemy) -> bool: return e.hp > 0.0 and _c().is_at_tower(e)):
		return
	_lamp_off_ticks = roundi(Abilities.lamp_off_s(_c().state) / Combat.TICK)
	_lamp_wait = Abilities.lamp_wait_s(_c().state)
	_lamp_t = _lamp_wait
	_c().emit_event({type = &"lamp_off", uid = 0, duration_s = _lamp_off_ticks * Combat.TICK, alone = not asked})


## L'amo lanciato dal giocatore a un nemico: chi lo lancia di solito resta quello di prima. Con 0 diventa manuale.
func _throw(uid: int) -> void:
	if uid == 0:
		_c().state.hook_by_hand = true
		return
	var slot := _free_hook()
	for e in _c().enemies:
		if e.uid == uid and slot >= 0 and (can_trap(e) or can_fish(e)):
			if can_fish(e):
				_fish(slot, e)
			else:
				_launch(slot, e)
			return
	_c().emit_event({type = &"hook_refused", uid = 0, why = &"recharge" if slot < 0 else &"nobody"})


## Da solo, quando alla luce non c'è nessuno, pesca il più vicino nel buio. I boss no: a tirarli lo decide chi gioca.
func _fish_alone() -> void:
	if _c().light <= 0.0 or is_hook_by_hand() or not hook_ready():
		return
	var best: Enemy = null
	for e in _c().enemies:
		if e.haul_t > Combat.EPSILON or can_trap(e):
			return
		if can_fish(e) and not e.is_boss and (best == null or e.r < best.r):
			best = e
	if best != null:
		_fish(_free_hook(), best)


## Comincia a tirarlo: lo fa arrivare pull(), un passo alla volta.
func _fish(slot: int, e: Enemy) -> void:
	_cast(slot, e)
	e.haul_t = _active_data().abilita.tira_s
	e.push_left_m = 0.0
	_c().emit_event({type = &"fished", uid = e.uid, duration_s = e.haul_t, slot = slot})


## Tira chi l'amo ha preso nel buio. Vero finché lo tira. Arrivato resta fermo un momento, e chi combatte colpisce lui.
func pull(e: Enemy) -> bool:
	if e.haul_t <= Combat.EPSILON:
		return false
	if _c().light <= 0.0:
		# Il mare si è ripreso la luce: la lenza lo perde.
		e.haul_t = 0.0
		return false
	var to := maxf(Combat.contact_distance(e), Abilities.hook_to_m(_c().light))
	if e.r > to:
		e.r = maxf(to, e.r - (e.r - to) * minf(1.0, Combat.TICK / e.haul_t))
	e.haul_t -= Combat.TICK
	if e.haul_t <= Combat.EPSILON:
		e.haul_t = 0.0
		_prey = e
		_keep(e, Abilities.hook_s(_c().state, e.is_boss, false))
		_c().emit_event({type = &"landed", uid = e.uid})
		_grow(_c().state.active(), Abilities.pescata_per_catch(_c().state))
	return true


## Vero se l'ultimo amo pronto va tenuto per chi, alla luce, deve ancora sparire nel buio. A mano si lancia lo stesso.
func _is_last_kept() -> bool:
	var free := 0
	for i in Abilities.hook_count(_c().state):
		free += int(_hook_t[i] <= Combat.EPSILON)
	return free == 1 and _c().enemies.any(func(e: Enemy) -> bool: return BossMoves.will_dive(e) and can_trap(e))


func _free_hook() -> int:
	for i in Abilities.hook_count(_c().state):
		if _hook_t[i] <= Combat.EPSILON:
			return i
	return -1


## Quale amo lo tiene: con due, quello lanciato a lui. Serve solo a chi lo disegna.
func _slot_of(e: Enemy) -> int:
	return maxi(0, _hooked.find(e.uid))


## L'amo parte verso di lui, e comincia a ricaricarsi.
func _cast(slot: int, e: Enemy) -> void:
	_hook_wait[slot] = Abilities.hook_wait_s(_c().state)
	_hook_t[slot] = _hook_wait[slot]
	_hooked[slot] = e.uid


func _launch(slot: int, e: Enemy) -> void:
	_cast(slot, e)
	if e.snap_t > Combat.EPSILON:
		_catch(e, slot)
	else:
		_hold(e, slot, false)


## Colto mentre scattava: vale intero e riempie la barra.
func _catch(e: Enemy, slot: int) -> void:
	e.snap_t = 0.0
	_grow(_c().state.active(), Abilities.pescata_per_snap(_c().state))
	if e.is_inhaling:
		# Chi trattiene il fiato non si ferma: lo trattiene di più.
		e.breath_t -= _active_data().abilita.fiato_s
		_c().emit_event({type = &"hook", uid = e.uid, duration_s = _active_data().abilita.fiato_s, caught = true, slot = slot})
		return
	_hold(e, slot, true)


func _hold(e: Enemy, slot: int, caught: bool) -> void:
	var duration := Abilities.hook_s(_c().state, e.is_boss, caught)
	_keep(e, duration)
	_c().emit_event({type = &"hook", uid = e.uid, duration_s = duration, caught = caught, slot = slot})


func _keep(e: Enemy, duration: float) -> void:
	e.hook_t = maxf(e.hook_t, duration)
	e.stun_t = maxf(e.stun_t, duration)


## `in_line` sono i nemici colpiti insieme, `share` è la quota del colpo che arriva a questo.
func _attack(e: Enemy, in_line: int, share := 1.0) -> void:
	var data := _active_data()
	var state := _c().state
	var is_focus: bool = data.abilita.id == &"fissare"
	if is_focus and e != _focus:
		_set_focus(e)
	var bonus: float = state.level_bonus() + Abilities.growth_damage(state, state.active())
	bonus += _ability_bonus(in_line) + _card_bonus() + Abilities.hero_damage(state)
	bonus += Abilities.home_damage(state, _bonus_band(e))
	if _synergy_on(&"lume_basso"):
		bonus += Db.card(&"lume_basso").get(state.light_mode, 0.0)
	if _c().is_in_dark(e):
		if e.uid not in _mired and _synergy_on(&"passi_nel_fango"):
			_mired[e.uid] = true
			var mud := Db.card(&"passi_nel_fango")
			e.stun_t = maxf(e.stun_t, (mud.durata_boss_s if e.is_boss else mud.durata_s) + Abilities.longer_hold_s(state, e.is_boss))
	var pointed := _synergy_on(&"faro_puntato") and e.uid not in _already_hit
	_already_hit[e.uid] = true
	if pointed and not is_focus:
		bonus += Db.card(&"faro_puntato").bonus_danno
	var amount: float = data.danno * multiplier(bonus) * share * (1.0 + vulnerability(e))
	if is_focus:
		focus_stacks += Db.card(&"faro_puntato").colpi_fissare if pointed else 1
		e.hits_in_row += 1
		if data.crescita.id == &"visioni" and e.hits_in_row >= data.crescita.dal_colpo and _fills_bar(e):
			_grow(state.active(), Abilities.visioni_per_hit(state))
	if data.crescita.id == &"pescata" and _fills_bar(e):
		_grow(state.active(), Abilities.pescata_per_hit(state))
	if state.has_card(&"fiocina_passante"):
		_pierce(e, amount)
	else:
		_c().damage(e, amount, state.active())


## Fiocina passante: una parte di ciò che avanza uccidendo passa a chi è più vicino, e così via.
func _pierce(first: Enemy, amount: float) -> void:
	var e := first
	while e != null and amount > 0.0:
		var arrives: float = maxf(e.data.danno_minimo, amount - e.data.corazza) if "corazza" in e.data else amount
		var left := arrives - e.hp
		var from := Vector2.from_angle(e.angle) * e.r
		_c().damage(e, amount, _c().state.active())
		if e.hp > 0.0 or left <= 0.0:
			return
		amount = left * Db.card(&"fiocina_passante").quota
		var near := _by_distance(_c().enemies.filter(can_hit), from)
		e = null if near.is_empty() else near[0]


## Bonus al danno dato dall'abilità.
func _ability_bonus(in_line: int) -> float:
	match _active_data().abilita.id:
		&"fissare":
			return focus_bonus()
		&"lama_di_luce":
			return Abilities.blade_damage(_c().state, in_line)
	return 0.0


## Bonus al danno dei patti, che valgono per chiunque sia attivo.
func _card_bonus() -> float:
	var bonus := 0.0
	if _has_card(&"olio_nero"):
		bonus += Db.card(&"olio_nero").bonus_danno
	if _has_card(&"voci_nella_nebbia"):
		bonus -= Db.card(&"voci_nella_nebbia").meno_danno
	return bonus


## Cambia il bersaglio di Fissare: la serie di colpi ricomincia.
func _set_focus(e: Enemy) -> void:
	# Tra un bersaglio e l'altro si passa anche da null: il bonus si dimezza solo lasciandone uno.
	if _focus != null:
		_focus.hits_in_row = 0
		_kept_bonus = focus_bonus() * Abilities.focus_kept(_c().state)
	_focus = e
	focus_stacks = 0


## Il nemico con questo uid, null se non c'è o non si può colpire.
func _hittable(uid: int) -> Enemy:
	for e in _c().enemies:
		if e.uid == uid and can_hit(e):
			return e
	return null


## Quello scelto dal giocatore, altrimenti chi sta già colpendo il faro, quello già fissato o quello con più salute.
## Se il fissato è uno che colpisce il faro resta lui finché muore. A parità, il primo comparso.
func _most_healthy() -> Enemy:
	if _ordered != null and can_hit(_ordered):
		return _ordered
	var held := _focus if _focus != null and can_hit(_focus) else null
	if held == null or not _c().is_at_tower(held):
		var biting := _nearest(_c().is_at_tower)
		if biting != null:
			return biting
	if held != null:
		return held
	var best: Enemy = null
	for e in _c().enemies:
		if can_hit(e) and (best == null or e.hp > best.hp):
			best = e
	return best


## Chi sta già colpendo il faro, altrimenti quello di prima finché muore o esce dalla luce, altrimenti il più vicino.
func _nearest_kept() -> Enemy:
	var held := _prey if _prey != null and can_hit(_prey) else null
	if held == null or not _c().is_at_tower(held):
		var biting := _nearest(_c().is_at_tower)
		if biting != null:
			return biting
	return held if held != null else _nearest()


## Chi sta già colpendo il faro, altrimenti il più vicino nel buio, altrimenti il più vicino.
func _nearest_heard() -> Enemy:
	var best := _nearest(_c().is_at_tower)
	if best == null:
		best = _nearest(_c().is_in_dark)
	return best if best != null else _nearest()


## Quello scelto dal giocatore, altrimenti quello con meno salute. A parità, il primo comparso.
## Con la Nenia in campo sarebbero sempre quelli che lei fa rialzare: da solo colpisce lei, e si volta solo verso chi sta per
## toccare il faro. Se lei non si può colpire torna a fare come sempre.
func _least_healthy() -> Enemy:
	if _ordered != null and can_hit(_ordered):
		return _ordered
	var best: Enemy = null
	if _c().veil != null and _c().veil.singer != null:
		best = _weakest(func(e: Enemy) -> bool: return e.is_boss or e.r <= AT_THE_DOOR_M)
	return best if best != null else _weakest()


func _weakest(accepts := Callable()) -> Enemy:
	var best: Enemy = null
	for e in _c().enemies:
		if can_hit(e) and (accepts.is_null() or accepts.call(e)) and (best == null or e.hp < best.hp):
			best = e
	return best


## La carta di chi combatte, se gli fa colpire altri nemici con una parte del danno. {} altrimenti.
func _side_card() -> Dictionary:
	var id := _c().state.char_card
	return Db.card(id) if id != &"" and "quota_danno" in Db.card(id) else {}


## Vero se un nemico si trova in una fascia di chi combatte.
func _is_at_home(e: Enemy) -> bool:
	return _c().band_of(e) in Abilities.home_bands(_c().state, _c().state.active())


## La fascia che conta per il danno e per la barra: con la Lanterna rossa ogni fascia accesa vale come quella
## di chi combatte. Chi colpire si sceglie come sempre.
func _bonus_band(e: Enemy) -> StringName:
	var band := _c().band_of(e)
	if _active_data().fascia == Bands.DARK and _c().is_in_dark(e):
		return Bands.DARK
	return _active_data().fascia if band != &"" and _c().is_artifact_on(&"lanterna_rossa") else band


func _fills_bar(e: Enemy) -> bool:
	return _bonus_band(e) in Abilities.home_bands(_c().state, _c().state.active())


## Il più vicino nel Cuore, altrimenti nelle fasce di chi combatte, altrimenti tra tutti: chi sta per colpire il
## faro viene prima di chi si colpisce meglio.
func _nearest_threat() -> Enemy:
	var best := _nearest(func(e: Enemy) -> bool: return _c().band_of(e) == &"cuore")
	if best == null:
		best = _nearest(_is_at_home)
	return best if best != null else _nearest()


## Il più vicino, tra quelli per cui `accepts` è vera se è data. A parità, il primo comparso.
func _nearest(accepts := Callable()) -> Enemy:
	var best: Enemy = null
	for e in _c().enemies:
		if can_hit(e) and (accepts.is_null() or accepts.call(e)) and (best == null or e.r < best.r):
			best = e
	return best


## I nemici attraversati dal raggio puntato a `angle`, dal più vicino, entro il numero massimo. Se il raggio
## è puntato su `main`, lui viene prima di tutti: è colpito anche con troppi altri davanti.
func _in_line(angle: float, main: Enemy = null) -> Array[Enemy]:
	var half_width := Abilities.beam_half_width_m(_c().state)
	var crossed := _c().enemies.filter(func(e: Enemy) -> bool:
		var offset := e.angle - angle
		return can_hit(e) and cos(offset) > 0.0 and absf(e.r * sin(offset)) <= half_width)
	_by_distance(crossed)
	if main == null:
		# Puntarlo su chi trattiene il fiato serve a colpire lui.
		for e in crossed:
			if e.is_inhaling:
				main = e
	if main != null:
		crossed.erase(main)
		crossed.push_front(main)
	return crossed.slice(0, Abilities.beam_targets(_c().state))


## Ordina dal più vicino a `from`, in metri dal faro. L'uid decide i pari: sort_custom da solo non
## mantiene l'ordine.
func _by_distance(list: Array[Enemy], from := Vector2.ZERO) -> Array[Enemy]:
	var distance := func(e: Enemy) -> float:
		return e.r if from == Vector2.ZERO else from.distance_to(Vector2.from_angle(e.angle) * e.r)
	list.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		var to_a: float = distance.call(a)
		var to_b: float = distance.call(b)
		return to_a < to_b if to_a != to_b else a.uid < b.uid)
	return list


## Ordina da chi ha meno salute. Come sopra, l'uid decide i pari.
func _by_health(list: Array[Enemy]) -> Array[Enemy]:
	list.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.hp < b.hp if a.hp != b.hp else a.uid < b.uid)
	return list


## Vero se l'eroe può colpire questo nemico: è alla luce, o poco oltre se qualcosa glielo permette.
func can_hit(e: Enemy) -> bool:
	return can_trap(e) or (e.hp > 0.0 and beyond_light_m() > 0.0 and e.r <= _c().light + beyond_light_m() \
			and not _c().is_untouchable(e))


## Vero se la Fossa può prendere questo nemico: solo alla luce, dove la si vede.
func can_trap(e: Enemy) -> bool:
	# `lit` è di inizio passo: la Risacca può averlo già riportato al buio.
	return e.hp > 0.0 and e.lit and e.r <= _c().light and not _c().is_untouchable(e)


## Vero se l'amo può tirarlo fuori dal buio, dovunque si vedano gli occhi. Il Relitto è troppo grosso. Non arriva a chi gli sta
## dietro o gli gira attorno, a chi si sta ancora rialzando, e a lampada spenta non pesca.
func can_fish(e: Enemy) -> bool:
	return _c().light > 0.0 and e.hp > 0.0 and e.kind != Wreck.SHIP and e.r > _c().light + Combat.EPSILON and not _c().is_untouchable(e) \
			and not e.is_rounding and e.rise_t <= Combat.EPSILON and e.haul_t <= Combat.EPSILON


## Fin dove colpisce l'eroe oltre la luce, in metri. Occhio nel buio e il Razzo si sommano: da soli arrivano
## uguale, e con la carta il Razzo non servirebbe a niente. Il Cieco arriva fin dove sente, e a chi aiuta indica la strada.
## Con Prima del raggio la indica al Guardiano fino a una distanza dal faro, che non si somma al resto.
## A lampada spenta arrivano solo il Cieco e il Razzo, che fa luce da sé.
func beyond_light_m() -> float:
	var by_hero := 0.0
	if _active_data().abilita.id == &"spegni":
		by_hero = maxf(0.0, Abilities.hearing_m(_c().state, _c().light) - _c().light)
	elif _c().light > 0.0 and Abilities.is_passive_on(_c().state, &"cieco"):
		by_hero = Abilities.pointing_m(_c().state)
	if _c().light > 0.0 and _synergy_on(&"occhio_nel_buio"):
		by_hero += Db.card(&"occhio_nel_buio").oltre_luce_m
	return maxf(by_hero, told_m()) + (Db.artifact(&"razzo").oltre_luce_m if _c().is_artifact_on(&"razzo") else 0.0)


## Quanto oltre la luce il Cieco dice al Guardiano chi arriva, in metri: solo con Prima del raggio.
func told_m() -> float:
	if _c().light <= 0.0 or not _synergy_on(&"prima_del_raggio"):
		return 0.0
	return maxf(0.0, Db.card(&"prima_del_raggio").fino_a_m - _c().light)


func _has_card(id: StringName) -> bool:
	return _c().state.has_card(id)


func _synergy_on(id: StringName) -> bool:
	return _c().state.synergy_on(id)


func _grow(id: StringName, amount: float) -> void:
	var growth := _c().state.growth
	growth[id] = minf(1.0, growth[id] + amount)


func _active_data() -> Dictionary:
	return Db.character(_c().state.active())


func _c() -> Combat:
	return _combat.get_ref()
