extends TestCase
## I valori attesi sono quelli decisi per il gioco.

const TICK := Combat.TICK
const HUGE_HP := 1e6


func test_becchino_hits_nearest() -> void:
	var c := _combat(&"becchino")
	var far := _dummy(c, 5.0)
	var near_one := _dummy(c, 4.0, PI)
	var hits := _hits(c, 8.05)
	eq(hits.size(), 11, "1.25 al secondo, il primo subito")
	near(hits[0].t, 0.0)
	for hit in hits:
		eq(hit.uid, near_one.uid)
		near(hit.amount, 30.0)
	near(far.hp, HUGE_HP)
	near(c.state.stats.damage_by_char[&"becchino"], 30.0 * 11)


func test_becchino_growth_and_level() -> void:
	var c := _combat(&"becchino")
	_dummy(c, 4.0)
	c.state.growth[&"becchino"] = 0.5
	near(_hits(c, TICK)[0].amount, 30.0 * 1.25)
	c = _combat(&"becchino", 5)
	c.state.growth[&"becchino"] = 1.0
	_dummy(c, 4.0)
	near(_hits(c, TICK)[0].amount, 30.0 * 1.58, 0.001, "crescita e round si sommano")


func test_anime() -> void:
	var c := _combat(&"becchino")
	for case: Array in [[&"naufrago", 5.0, 0.02], [&"larva", 1.0, 0.04], [&"naufrago", 5.1, 0.04]]:
		c.damage(c.spawn(case[0], 0.0, case[1]), 1000.0, &"becchino")
		near(c.state.growth[&"becchino"], case[2], 0.0001, "%s a %s m" % [case[0], case[1]])
	c.state.growth[&"becchino"] = 0.99
	c.damage(c.spawn(&"naufrago", 0.0, 1.0), 1000.0, &"becchino")
	eq(c.state.growth[&"becchino"], 1.0, "barra piena")
	for id: StringName in [&"veggente", &"guardiano"]:
		c = _combat(id)
		c.damage(c.spawn(&"naufrago", 0.0, 1.0), 1000.0, id)
		eq(c.state.growth[&"becchino"], 0.0, "solo mentre è attivo")


func test_fossa() -> void:
	var c := _combat(&"becchino")
	var boss := _walker(c, 5.0, &"palombaro")
	var fourth := _walker(c, 5.5)
	var second := _walker(c, 4.5)
	var first := _walker(c, 4.0)
	c.step()
	near(first.stun_t, 3.0)
	near(second.stun_t, 3.0)
	near(boss.stun_t, 2.0)
	eq(fourth.stun_t, 0.0, "solo i 3 più vicini")
	var fossa := _events(c, &"fossa")
	eq(fossa.size(), 1)
	eq(fossa[0].uids, [first.uid, second.uid, boss.uid])
	var start := first.r
	_advance(c, 3.0)
	near(first.r, start, 0.001, "bloccato per 3 s")
	c.step()
	ok(first.r < start, "poi riparte")
	for growth: float in [0.0, 1.0]:
		c = _combat(&"becchino")
		c.state.growth[&"becchino"] = growth
		_dummy(c, 4.0)
		var times: Array[float] = []
		while c.t < 40.0:
			var time := c.t
			c.step()
			if not _events(c, &"fossa").is_empty():
				times.append(time)
			c.events.clear()
		near(times[0], 0.0, 0.001, "subito pronta")
		for i in range(1, times.size()):
			near(times[i] - times[i - 1], 6.0 if growth == 1.0 else 12.0, 0.001, "attesa %d" % i)


func test_fossa_waits_for_light() -> void:
	var c := _combat(&"becchino")
	var dark := _dummy(c, 8.0)
	_advance(c, 3.0)
	eq(_events(c, &"fossa").size(), 0, "al buio resta pronta")
	dark.r = 5.0
	c.step()
	eq(_events(c, &"fossa").size(), 1)


func test_fossa_never_shortens_stun() -> void:
	var c := _combat(&"becchino")
	var e := _walker(c, 4.0)
	e.stun_t = 10.0
	c.step()
	near(e.stun_t, 10.0 - TICK)


func test_veggente_focus() -> void:
	var c := _combat(&"veggente")
	var first := _dummy(c, 5.0)
	var amounts := _amounts(_hits(c, 6.0))
	near(amounts[0], 22.0)
	near(amounts[1], 24.2)
	near(amounts[2], 26.4)
	near(amounts[9], 41.8)
	near(amounts[10], 44.0)
	near(amounts[11], 44.0, 0.001, "tetto")
	eq(first.hits_in_row, amounts.size())
	eq(c.attacks.focus_stacks, amounts.size())
	var second := _dummy(c, 4.0)
	c.damage(first, 2.0 * HUGE_HP, &"veggente")
	c.events.clear()
	var hits := _hits(c, 0.9)
	eq(hits[0].uid, second.uid)
	near(hits[0].amount, 22.0, 0.001, "bersaglio nuovo")
	near(hits[1].amount, 24.2)
	eq(second.hits_in_row, 2)


func test_veggente_keeps_target() -> void:
	var c := _combat(&"veggente")
	var weak := _dummy(c, 3.0)
	var strong := _dummy(c, 5.0)
	strong.hp = 2.0 * HUGE_HP
	eq(_hits(c, 1.0)[0].uid, strong.uid, "quello con più salute")
	weak.hp = 3.0 * HUGE_HP
	for hit in _hits(c, 3.0):
		eq(hit.uid, strong.uid)


func test_veggente_loses_target_in_dark() -> void:
	var c := _combat(&"veggente")
	var e := _dummy(c, 5.0)
	_hits(c, 1.2)
	eq(c.attacks.focus_stacks, 3)
	# Esce e rientra tra un colpo e l'altro: la serie è comunque finita.
	e.r = 7.0
	c.step()
	eq(c.attacks.focus_stacks, 0)
	eq(e.hits_in_row, 0)
	e.r = 5.0
	near(_hits(c, 0.5)[0].amount, 22.0)


func test_visioni() -> void:
	var c := _combat(&"veggente")
	var e := _dummy(c, 5.0)
	_hits(c, TICK)
	eq(c.state.growth[&"veggente"], 0.0, "il primo colpo non conta")
	_hits(c, 1.0)
	near(c.state.growth[&"veggente"], 0.03, 0.0001)
	c.damage(e, 2.0 * HUGE_HP, &"veggente")
	_dummy(c, 5.0)
	_hits(c, 0.5)
	near(c.state.growth[&"veggente"], 0.03, 0.0001, "il primo sul bersaglio nuovo")
	_hits(c, 60.0)
	eq(c.state.growth[&"veggente"], 1.0)


func test_guardiano_pierces_line() -> void:
	for case: Array in [[0.0, 3], [0.49, 3], [0.5, 4], [1.0, 5]]:
		var c := _combat(&"guardiano")
		c.state.growth[&"guardiano"] = case[0]
		var line: Array[Enemy] = []
		# Creati dal più lontano: conta la distanza, non l'ordine di arrivo.
		for r: float in [5.5, 5.0, 4.5, 4.0, 3.5, 3.0]:
			line.push_front(_dummy(c, r))
		var hits := _hits(c, TICK)
		eq(hits.map(func(h: Dictionary) -> int: return h.uid),
				line.slice(0, case[1]).map(func(e: Enemy) -> int: return e.uid), "crescita %s" % case[0])


func test_guardiano_beam_width() -> void:
	for case: Array in [[4.0, 0.6, false], [4.0, 0.4, true], [-4.0, 0.0, false], [-4.0, 0.4, false]]:
		var c := _combat(&"guardiano")
		_dummy(c, 3.0, 1.0)
		var position := Vector2(case[0], case[1])
		var other := _dummy(c, position.length(), 1.0 + position.angle())
		_hits(c, TICK)
		eq(other.hp < HUGE_HP, case[2], "a %s m di lato, %s avanti" % [case[1], case[0]])


func test_guardiano_narrow_light() -> void:
	for case: Array in [[4.0, 24.0], [7.0, 19.5], [10.0, 15.0]]:
		var c := _combat(&"guardiano")
		c.state.light = case[0]
		_dummy(c, 2.0)
		near(_hits(c, TICK)[0].amount, case[1], 0.001, "luce %s" % case[0])
	var c := _combat(&"guardiano")
	c.state.light = 10.0
	_dummy(c, 2.0)
	_dummy(c, 5.0, PI, &"falena")
	_advance(c, 0.5)
	near(c.light, 9.5)
	c.events.clear()
	near(_hits(c, 1.0)[0].amount, 15.0, 0.001, "conta la luce regolata")


func test_guardiano_growth() -> void:
	var c := _combat(&"guardiano")
	c.state.light = 4.0
	c.state.growth[&"guardiano"] = 1.0
	_dummy(c, 2.0)
	near(_hits(c, TICK)[0].amount, 15.0 * 2.1)


func test_attack_speed_not_rounded() -> void:
	var c := _combat(&"veggente")
	c.state.growth[&"veggente"] = 1.0
	var e := _dummy(c, 5.0)
	near(c.attacks.attack_rate(e), 2.2)
	near(_hits(c, 60.0).size(), 132, 1.0)


## Dopo un'attesa a vuoto il primo colpo è immediato e il primo intervallo è intero.
func test_intervals_after_waiting() -> void:
	for case: Array in [[&"becchino", 0.8], [&"veggente", 0.5], [&"guardiano", 1.0]]:
		for wait: float in [0.0, 1.0]:
			var c := _combat(case[0])
			var e := _dummy(c, 8.0)
			_advance(c, wait)
			e.r = 5.0
			var start := c.t
			var hits := _hits(c, 2.05)
			near(hits[0].t, start, 0.001, "%s, subito" % case[0])
			near(hits[1].t - hits[0].t, case[1], 0.001, "%s, primo intervallo" % case[0])
			near(hits[2].t - hits[1].t, case[1], 0.001, "%s, secondo intervallo" % case[0])


func test_fossa_interval_after_waiting() -> void:
	var c := _combat(&"becchino")
	var e := _dummy(c, 8.0)
	_advance(c, 3.0)
	e.r = 5.0
	c.step()
	eq(_events(c, &"fossa").size(), 1)
	_advance(c, 11.95)
	eq(_events(c, &"fossa").size(), 1, "prima di 12 s")
	c.step()
	eq(_events(c, &"fossa").size(), 2, "a 12 s")


func test_first_attack_is_immediate() -> void:
	var c := _combat(&"guardiano")
	var e := _dummy(c, 8.0)
	eq(_hits(c, 3.3).size(), 0)
	e.r = 5.0
	eq(_hits(c, TICK).size(), 1)
	# L'attesa a vuoto non accumula colpi.
	eq(_hits(c, 0.95).size(), 0)
	eq(_hits(c, TICK).size(), 1)


func test_no_leak() -> void:
	for id: StringName in [&"becchino", &"veggente", &"guardiano"]:
		var s := _state(id, 1)
		var c := Combat.new(s, RoundGen.generate(s))
		while not c.finished:
			c.step()
		ok(c.state.stats.damage_by_char[id] > 0.0, "nessun attacco")
		var combat_ref: WeakRef = weakref(c)
		var attacks_ref: WeakRef = weakref(c.attacks)
		c = null
		ok(combat_ref.get_ref() == null, "combattimento ancora in memoria")
		ok(attacks_ref.get_ref() == null, "attacchi ancora in memoria")


func test_cap() -> void:
	var c := _combat(&"becchino")
	eq(c.attacks.multiplier(5.0), 3.0)
	near(c.attacks.multiplier(0.5), 1.5)
	eq(c.attacks.multiplier(0.0), 1.0)
	Db.override("personaggi.veggente.passiva.danno_subito", 0.9)
	Db.override("personaggi.becchino.crescita.bonus_danno", 9.0)
	c.state.growth[&"becchino"] = 1.0
	_dummy(c, 4.0).marked = true
	near(_hits(c, TICK)[0].amount, 30.0 * 3.0 * 1.5, 0.001, "entrambi i limiti")
	Db.reset()


func test_dark_is_untouchable() -> void:
	for id: StringName in [&"becchino", &"veggente", &"guardiano"]:
		var c := _combat(id)
		var dark := _dummy(c, c.light + 0.1)
		_advance(c, 3.0)
		_dummy(c, 5.0)
		_advance(c, 3.0)
		ok(_events(c, &"hit").size() > 0, "%s non attacca" % id)
		near(dark.hp, HUGE_HP, 0.001, id)


func test_passives_only_in_support() -> void:
	# Marchio
	for case: Array in [[0.0, 0.2], [1.0, 0.3]]:
		var c := _combat(&"becchino")
		c.state.growth[&"veggente"] = case[0]
		var marked := _dummy(c, 4.0)
		marked.marked = true
		near(c.attacks.vulnerability(marked), case[1])
		near(_hits(c, TICK)[0].amount, 30.0 * (1.0 + case[1]))
		near(c.attacks.vulnerability(_dummy(c, 5.0)), 0.0, 0.001, "senza Marchio")
	var active := _combat(&"veggente")
	var target := _dummy(active, 4.0)
	target.marked = true
	near(active.attacks.vulnerability(target), 0.0)
	near(_hits(active, TICK)[0].amount, 22.0, 0.001, "veggente attiva")
	# Terra smossa
	for case: Array in [[&"veggente", 0.0, 0.8], [&"veggente", 1.0, 0.7], [&"becchino", 1.0, 1.0]]:
		var c := _combat(case[0])
		c.state.growth[&"becchino"] = case[1]
		var inside := _walker(c, 4.9)
		var outside := _walker(c, 5.5)
		inside.entered = true
		outside.entered = true
		# La Fossa bloccherebbe solo dal passo dopo.
		c.step()
		near((inside.prev_r - inside.r) / TICK, case[2], 0.001, "%s attivo" % case[0])
		near((outside.prev_r - outside.r) / TICK, 1.0, 0.001, "oltre 5 m")


func test_luce_ferma_once() -> void:
	for growth: float in [0.0, 1.0]:
		var c := _combat(&"becchino")
		c.state.growth[&"guardiano"] = growth
		# La Fossa sta ferma: qui si misura solo la velocità.
		Db.override("personaggi.becchino.abilita.nemici", 0)
		var e := _walker(c, 6.02)
		c.step()
		eq(e.entered, false)
		var start := e.r
		_advance(c, 1.5)
		near(start - e.r, 1.5 * (0.7 if growth == 0.0 else 0.55), 0.001, "rallentato per 1.5 s")
		start = e.r
		_advance(c, 0.5)
		near(start - e.r, 0.5, 0.001, "poi normale")
		c.state.light = 4.0
		c.step()
		eq(e.lit, false)
		c.state.light = 6.0
		c.step()
		eq(e.lit, true)
		eq(e.slow_entry_t, 0.0, "solo al primo ingresso")
		Db.reset()
	var c := _combat(&"guardiano")
	var e := _walker(c, 5.5)
	c.step()
	near(e.prev_r - e.r, TICK, 0.001, "guardiano attivo")


func test_disabled() -> void:
	for id: StringName in [&"becchino", &"veggente", &"guardiano"]:
		var c := _combat(id)
		c.attackers_enabled = false
		var e := _walker(c, 2.9)
		e.marked = true
		_advance(c, 1.0)
		eq(_events(c, &"hit").size() + _events(c, &"fossa").size(), 0)
		near(e.r, 1.9, 0.001, "nessun rallentamento")
		near(c.attacks.vulnerability(e), 0.0)
		c.damage(e, 2.0 * HUGE_HP, id)
		eq(c.state.growth[id], 0.0)


func test_same_result_with_attacks() -> void:
	for id: StringName in [&"becchino", &"veggente", &"guardiano"]:
		var results: Array[Dictionary] = []
		for record: bool in [true, false]:
			var s := _state(id, 9)
			var c := Combat.new(s, RoundGen.generate(s))
			c.record_events = record
			while not c.finished:
				c.step()
			results.append({t = c.t, state = s.to_dict()})
		ok(results[0] == results[1], "%s: esiti diversi" % id)


## Un combattimento vuoto con `id` attivo e gli altri due in supporto. Il faro non può cadere.
func _combat(id: StringName, number := 1) -> Combat:
	var s := _state(id, number)
	s.hp = HUGE_HP
	return Combat.new(s, {groups = [], boss = &""})


## `id` occupa il blocco del round, così è lui l'attivo.
func _state(id: StringName, number: int) -> RunState:
	var s := RunState.new_run(5)
	var order: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
	order.erase(id)
	@warning_ignore("integer_division")
	order.insert((number - 1) / 5, id)
	s.char_order = order
	s.round = number
	# Le distanze di questi test sono pensate per una luce a 6 m.
	s.light = 6.0
	return s


## Un nemico che cammina e non muore.
func _walker(c: Combat, r: float, kind := &"naufrago") -> Enemy:
	var e := c.spawn(kind, 0.0, r)
	e.hp = HUGE_HP
	return e


## Un nemico fermo che non muore.
func _dummy(c: Combat, r: float, angle := 0.0, kind := &"naufrago") -> Enemy:
	var e := c.spawn(kind, angle, r)
	e.hp = HUGE_HP
	e.stun_t = 1000.0
	return e


func _advance(c: Combat, seconds: float) -> void:
	for i in roundi(seconds / TICK):
		c.step()


## I colpi dati avanzando di un certo tempo: {t, uid, amount, source}.
func _hits(c: Combat, seconds: float) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	c.events.clear()
	for i in roundi(seconds / TICK):
		var time := c.t
		c.step()
		for event in _events(c, &"hit"):
			event.t = time
			hits.append(event)
		c.events.clear()
	return hits


func _amounts(hits: Array[Dictionary]) -> Array[float]:
	var amounts: Array[float] = []
	for hit in hits:
		amounts.append(hit.amount)
	return amounts


func _events(c: Combat, type: StringName) -> Array[Dictionary]:
	return c.events.filter(func(event: Dictionary) -> bool: return event.type == type)
