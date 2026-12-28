class_name Attacks
extends RefCounted
## Attacchi, abilità e crescita del personaggio attivo. Appartiene a un Combat, che lo fa avanzare.

## Colpi di seguito già dati al bersaglio di Fissare.
var focus_stacks := 0

## Solo un riferimento debole: Combat possiede già questo oggetto, e un ciclo non si libera mai.
var _combat: WeakRef
## Tempo che manca al prossimo attacco e alla prossima Fossa.
var _attack_t := 0.0
var _fossa_t := 0.0
## Il bersaglio di Fissare, null se non c'è.
var _focus: Enemy
## Bonus di Fissare conservato dai bersagli precedenti (Terzo occhio).
var _kept_bonus := 0.0
## uid di chi ha già ricevuto un attacco (Faro puntato).
var _already_hit := {}


func _init(c: Combat) -> void:
	_combat = weakref(c)


## Avanza di un passo: prima l'abilità, poi l'attacco.
func step() -> void:
	if _focus != null and not _can_hit(_focus):
		_set_focus(null)
	if _active_data().abilita.id == &"fossa":
		_step_fossa()
	# Un tempo già a zero vuol dire che si aspettava un bersaglio.
	var was_waiting := _attack_t <= Combat.EPSILON
	_attack_t -= Combat.TICK
	if _attack_t > Combat.EPSILON:
		return
	var hit := targets()
	if hit.is_empty():
		_attack_t = 0.0
		return
	_attack_t = Combat.next_wait(_attack_t, 1.0 / attack_rate(hit[0]), was_waiting)
	_attack(hit[0])
	for e: Enemy in hit.slice(1):
		_attack(e, Db.card(&"doppia_pala").quota_danno if _has_card(&"doppia_pala") else 1.0)


## Moltiplicatore del danno per la somma di tutti i bonus, entro il limite.
func multiplier(bonus: float) -> float:
	return minf(Db.rules().limiti.moltiplicatore_colpo, 1.0 + bonus)


## Danno in più subìto da un nemico, entro il limite: 0.2 = +20%.
func vulnerability(e: Enemy) -> float:
	var total := 0.0
	if _c().is_marked(e):
		total += Db.character(&"veggente").passiva.danno_subito * _c().state.passive_power(&"veggente")
	if _synergy_on(&"fossa_luminosa") and (e.stun_t > Combat.EPSILON or e.slow > 0.0):
		total += Db.card(&"fossa_luminosa").danno_subito
	return minf(total, Db.rules().limiti.danno_subito)


## Attacchi al secondo contro un bersaglio.
func attack_rate(target: Enemy) -> float:
	var data := _active_data()
	var bonus: float = data.crescita.get("bonus_velocita", 0.0) * _growth()
	if _has_card(&"vetro_incrinato"):
		bonus += Db.card(&"vetro_incrinato").bonus_velocita
	if _has_card(&"presagio") and target.hp > Db.card(&"presagio").soglia_salute * target.max_hp:
		bonus += Db.card(&"presagio").bonus_velocita
	return data.colpi_s * (1.0 + bonus)


## Chi verrebbe colpito adesso, il bersaglio principale per primo.
func targets() -> Array[Enemy]:
	var data := _active_data()
	var result: Array[Enemy] = []
	var main := _most_healthy() if data.bersaglio == &"piu_salute" else _nearest()
	if main == null:
		return result
	if "mezza_larghezza_m" in data:
		return _in_line(main)
	if _has_card(&"doppia_pala"):
		return _by_distance(_c().enemies.filter(_can_hit)).slice(0, 1 + Db.card(&"doppia_pala").nemici_extra)
	result.append(main)
	return result


## Bonus al danno di Fissare in questo momento: 0.3 = +30%. Zero se la Veggente non ha ancora colpito.
func focus_bonus() -> float:
	var ability: Dictionary = Db.character(&"veggente").abilita
	var per_hit: float = Db.card(&"sguardo_lungo").per_colpo if _has_card(&"sguardo_lungo") else ability.per_colpo
	return minf(ability.bonus_max, _kept_bonus + per_hit * focus_stacks)


## Da chiamare quando un nemico muore, chiunque l'abbia ucciso.
func on_death(e: Enemy) -> void:
	var growth: Dictionary = _active_data().crescita
	if growth.id == &"anime":
		var radius: float = Db.card(&"fame_di_terra").raggio_m if _has_card(&"fame_di_terra") else growth.raggio_m
		if e.r <= radius:
			_grow(_c().state.active(), growth.per_morte)
	if _triggers(&"nome_sulla_lapide", e) and e.r <= Db.card(&"nome_sulla_lapide").raggio_m:
		for id: StringName in Db.card(&"nome_sulla_lapide").di:
			_grow(id, Db.card(&"nome_sulla_lapide").barra)
	if _triggers(&"epitaffio", e):
		_explode(e)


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
	if _fossa_t > Combat.EPSILON:
		return
	var data := _active_data()
	var ability: Dictionary = data.abilita
	var count: int = ability.nemici
	var duration: float = ability.durata_s
	if _has_card(&"fossa_comune"):
		count = Db.card(&"fossa_comune").nemici
		duration += Db.card(&"fossa_comune").durata_extra_s
	var trapped := _by_distance(_c().enemies.filter(_can_hit)).slice(0, count)
	if trapped.is_empty():
		_fossa_t = 0.0
		return
	_fossa_t = Combat.next_wait(_fossa_t, lerpf(ability.attesa_s, data.crescita.attesa_s, _growth()), was_waiting)
	var uids: Array[int] = []
	for e: Enemy in trapped:
		e.stun_t = maxf(e.stun_t, ability.durata_boss_s if e.is_boss else duration)
		uids.append(e.uid)
	_c().emit_event({type = &"fossa", uid = 0, uids = uids})


## `share` è la quota del colpo che arriva a questo bersaglio.
func _attack(e: Enemy, share := 1.0) -> void:
	var data := _active_data()
	var state := _c().state
	var is_focus: bool = data.abilita.id == &"fissare"
	if is_focus and e != _focus:
		_set_focus(e)
	var bonus: float = state.level_bonus() + data.crescita.get("bonus_danno", 0.0) * _growth()
	bonus += _ability_bonus() + _card_bonus()
	var pointed := _synergy_on(&"faro_puntato") and e.uid not in _already_hit
	_already_hit[e.uid] = true
	if pointed and not is_focus:
		bonus += Db.card(&"faro_puntato").bonus_danno
	var amount: float = data.danno * multiplier(bonus) * share * (1.0 + vulnerability(e))
	if is_focus:
		focus_stacks += Db.card(&"faro_puntato").colpi_fissare if pointed else 1
		e.hits_in_row += 1
		if data.crescita.id == &"visioni" and e.hits_in_row >= data.crescita.dal_colpo:
			_grow(state.active(), data.crescita.per_colpo)
	_c().damage(e, amount, state.active())


## Bonus al danno dato dall'abilità.
func _ability_bonus() -> float:
	var ability: Dictionary = _active_data().abilita
	match ability.id:
		&"fissare":
			return focus_bonus()
		&"fuoco_stretto":
			if _has_card(&"stoppino_corto"):
				var card := Db.card(&"stoppino_corto")
				return card.bonus_danno * inverse_lerp(ability.luce_larga_m, card.luce_min_m, _c().state.light)
			return ability.bonus_danno * inverse_lerp(ability.luce_larga_m, ability.luce_stretta_m, _c().state.light)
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
		var share: float = Db.card(&"terzo_occhio").quota_mantenuta if _has_card(&"terzo_occhio") else 0.0
		_kept_bonus = _ability_bonus() * share
	_focus = e
	focus_stacks = 0


## Quello già fissato, altrimenti quello con più salute. A parità, il primo comparso.
func _most_healthy() -> Enemy:
	if _focus != null and _can_hit(_focus):
		return _focus
	var best: Enemy = null
	for e in _c().enemies:
		if _can_hit(e) and (best == null or e.hp > best.hp):
			best = e
	return best


## Il più vicino. A parità, il primo comparso.
func _nearest() -> Enemy:
	var best: Enemy = null
	for e in _c().enemies:
		if _can_hit(e) and (best == null or e.r < best.r):
			best = e
	return best


## I nemici attraversati dal raggio puntato su `main`, dal più vicino, entro il numero massimo.
func _in_line(main: Enemy) -> Array[Enemy]:
	var data := _active_data()
	var crossed := _c().enemies.filter(func(e: Enemy) -> bool:
		var offset := e.angle - main.angle
		return _can_hit(e) and cos(offset) > 0.0 and absf(e.r * sin(offset)) <= data.mezza_larghezza_m)
	var count: int = data.nemici + floori(data.crescita.nemici_extra * _growth())
	if _has_card(&"cristallo"):
		count += Db.card(&"cristallo").nemici_extra
	return _by_distance(crossed).slice(0, count)


## Ordina dal più vicino. L'uid decide i pari: sort_custom da solo non mantiene l'ordine.
func _by_distance(list: Array[Enemy]) -> Array[Enemy]:
	list.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return a.r < b.r if a.r != b.r else a.uid < b.uid)
	return list


func _can_hit(e: Enemy) -> bool:
	if e.hp <= 0.0:
		return false
	return e.lit or (_synergy_on(&"occhio_nel_buio") and e.r <= _c().light + Db.card(&"occhio_nel_buio").oltre_luce_m)


func _has_card(id: StringName) -> bool:
	return _c().state.has_card(id)


func _synergy_on(id: StringName) -> bool:
	return _c().state.synergy_on(id)


func _growth() -> float:
	return _c().state.growth[_c().state.active()]


func _grow(id: StringName, amount: float) -> void:
	var growth := _c().state.growth
	growth[id] = minf(1.0, growth[id] + amount)


func _active_data() -> Dictionary:
	return Db.character(_c().state.active())


func _c() -> Combat:
	return _combat.get_ref()
