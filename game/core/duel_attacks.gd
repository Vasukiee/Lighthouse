class_name DuelAttacks
extends Attacks
## Gli attacchi dell'eroe in un duello: stesso eroe, stesse carte, ma l'ordine resta finché non si preme Auto, il
## raggio resta dov'è puntato anche a vuoto e la Fossa prende solo dove si apre.


func can_hit(e: Enemy) -> bool:
	return e.hp > 0.0 and e.r <= _c().light and _duel().can_be_hit(e)


func can_trap(_e: Enemy) -> bool:
	return false


## Finché gli occhi sono chiusi non succede niente, nemmeno un ordine.
func can_obey(order: Dictionary) -> bool:
	return _duel().is_open() and super(order)


## Dimentica il nemico scelto dal giocatore e quello già fissato: si ricomincia a cercare.
func forget_target() -> void:
	_ordered = null
	_set_focus(null)
	_kept_bonus = 0.0


## Nel duello l'amo non si lancia: la prende da solo, e un ordine molla la lenza. Resta all'eroe, vedi Duel._on_order().
func _throw(_uid: int) -> void:
	_c().state.standing_order = {}


## Nel duello l'amo è sempre quello che la tiene.
func is_hook_by_hand() -> bool:
	return false


## Nel duello nessuno arriva dal buio.
func _fish_alone() -> void:
	pass


## Dimentica la Fossa chiesta nel silenzio: si aprirebbe a vuoto appena si aprono gli occhi.
func forget_fossa() -> void:
	_fossa_at = null


func obey(order: Dictionary) -> void:
	super(order)
	_duel()._on_order(order)


func targets() -> Array[Enemy]:
	if not has_order() and _duel().hero_waits():
		return []
	var order := _c().state.standing_order
	if order.get("kind") != &"direction":
		return super()
	return _in_line(order.angle)


func step() -> void:
	var order := _c().state.standing_order
	var ready := _attack_t - Combat.TICK <= Combat.EPSILON
	super()
	if ready and order.get("kind") == &"direction" and _attack_t == 0.0:
		# Il raggio parte lo stesso, dove è puntato.
		_attack_t = 1.0 / attack_rate()
		_c().emit_event({type = &"beam_idle", uid = 0, angle = order.angle})


func on_death(e: Enemy, source: StringName) -> void:
	_sew(e, source)


## Chi va lasciato per ultimo viene dopo tutti gli altri, anche se ha meno salute.
func _least_healthy() -> Enemy:
	if ordered_target() != null:
		return _ordered
	var hittable := _by_health(_c().enemies.filter(can_hit))
	return null if hittable.is_empty() else hittable[0]


func _by_health(list: Array[Enemy]) -> Array[Enemy]:
	var last := super(list).filter(_duel().is_last_choice)
	for e: Enemy in last:
		list.erase(e)
	list.append_array(last)
	return list


func _step_fossa() -> void:
	_fossa_t -= Combat.TICK
	var by_hand: bool = _c().state.standing_order.get("kind") == &"fossa"
	var at: Variant = _fossa_at
	_fossa_at = null
	if _fossa_t > Combat.EPSILON:
		if at != null:
			_c().emit_event({type = &"fossa_refused", uid = 0, why = &"recharge"})
		return
	_fossa_t = 0.0
	if by_hand and at == null:
		return
	var caught := _duel().caught_by_fossa(at if at != null else Vector2.ZERO, by_hand)
	if caught.is_empty():
		if at != null:
			# Aperta a vuoto si ricarica lo stesso, e con più calma: se no basterebbe chiederla di continuo.
			_recharge_fossa(true)
			_c().emit_event({type = &"fossa_empty", uid = 0, at = at})
		return
	_recharge_fossa(not _duel().is_right_moment())
	_c().emit_event({type = &"fossa", uid = 0, uids = caught.map(func(e: Enemy) -> int: return e.uid)})
	for e in caught:
		_duel()._on_fossa(e)


## `wasted`: si è aperta e lei non c'è finita dentro.
func _recharge_fossa(wasted: bool) -> void:
	var data := _duel().data
	_fossa_wait = data.fossa_vuota_s if wasted \
			else minf(Abilities.fossa_wait_s(_c().state), data.fossa_ricarica_s)
	_fossa_t = _fossa_wait


## L'eroe rende sempre come nella sua fascia.
func _bonus_band(_e: Enemy) -> StringName:
	return _active_data().fascia


## Le carte del Pescatore e del Cieco parlano di ciò che in un duello non c'è: la rete, l'amo, la folla, il buio.
func _synergy_on(id: StringName) -> bool:
	return &"pescatore" not in Db.card(id).di and &"cieco" not in Db.card(id).di and super(id)


## Nel duello le barre non salgono: la salute della Nemesi è già calcolata su quella di adesso.
func _grow(_id: StringName, _amount: float) -> void:
	pass


func _duel() -> Duel:
	return _c() as Duel
