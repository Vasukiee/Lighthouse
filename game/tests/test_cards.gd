extends TestCase
## I valori attesi sono quelli decisi per il gioco.
## Gli effetti di fine round si provano con le fasi della partita.

const TICK := Combat.TICK
const HUGE_HP := 1e6


func test_offer() -> void:
	for number in 500:
		var s := RunState.new_run(number)
		s.char_order = RunState.shuffled(Db.ids(&"personaggi"), s.rng("test"))
		var seen: Array[StringName] = []
		for block in 3:
			s.round = 1 + 5 * block
			var offered := Deck.offer(s)
			eq(offered, Deck.offer(s), "stesso stato, stesse carte")
			eq(offered.map(func(id: StringName) -> StringName: return Db.card(id).tipo),
					[&"personaggio", &"sincronia", &"patto"], "seme %d" % number)
			if offered.size() != 3:
				return
			eq(Db.card(offered[0]).di, [s.active()], "seme %d" % number)
			ok(s.active() in Db.card(offered[1]).di, "seme %d: sincronia di altri" % number)
			for id in offered:
				ok(id not in seen, "seme %d: %s ripetuta" % [number, id])
			seen.append_array(offered)
			Deck.take(s, offered[number % 3])
			eq(s.seen_cards, seen)


func test_offer_reaches_every_card() -> void:
	var seen := {}
	for number in 200:
		var s := RunState.new_run(number)
		s.char_order = RunState.shuffled(Db.ids(&"personaggi"), s.rng("test"))
		for id in Deck.offer(s):
			seen[id] = true
	eq(seen.size(), 21)


func test_take() -> void:
	var s := _state(&"becchino", 1)
	s.offered.assign([&"doppia_pala", &"epitaffio", &"olio_nero"])
	eq(Deck.take(s, &"doppia_pala"), true)
	eq(s.char_card, &"doppia_pala")
	eq(s.cards, [])
	eq(s.seen_cards, [&"doppia_pala", &"epitaffio", &"olio_nero"])
	eq(s.offered, [])
	s.round = 6
	s.offered.assign([&"presagio", &"faro_puntato", &"notte_corta"])
	Deck.take(s, &"faro_puntato")
	eq(s.char_card, &"", "la carta di chi esce non vale più")
	eq(s.cards, [&"faro_puntato"])
	eq(s.seen_cards.size(), 6)
	eq(s.stats.cards_taken, [&"doppia_pala", &"faro_puntato"])
	eq(s.oil, 20)
	eq(s.debt_rounds, 0)
	near(s.hp, 80.0)


func test_take_needs_an_offer() -> void:
	var s := _state(&"becchino", 1)
	for offered: Array in [[], [&"doppia_pala", &"epitaffio", &"olio_nero"]]:
		s.offered.assign(offered)
		var before := s.to_dict()
		eq(Deck.take(s, &"debito"), false, str(offered))
		eq(s.to_dict(), before, "nessun effetto")


func test_take_clamps_light() -> void:
	var s := _state(&"guardiano", 1)
	_take(s, &"stoppino_corto")
	near(s.min_light(), 3.0)
	s.light = 3.0
	s.round = 6
	_take(s, &"olio_nero")
	near(s.light, 4.0)


func test_debito() -> void:
	var s := _state(&"becchino", 1)
	_take(s, &"debito")
	eq(s.oil, 220)
	eq(s.debt_rounds, 2)


func test_vetro_incrinato() -> void:
	for case: Array in [[140.0, 98.0], [50.0, 50.0]]:
		var s := _state(&"becchino", 1)
		s.upgrades[&"mura"] = 2
		s.hp = case[0]
		_take(s, &"vetro_incrinato")
		near(s.max_hp(), 98.0)
		near(s.hp, case[1])
	for case: Array in [[&"becchino", 1.4375], [&"veggente", 2.3], [&"guardiano", 1.15]]:
		var c := _combat(case[0], [&"vetro_incrinato"])
		near(c.attacks.attack_rate(_dummy(c, 4.0)), case[1])
	near(_hits(_with_dummy(&"becchino", [&"vetro_incrinato"]), 60.0).size(), 87, 0.0)


func test_doppia_pala() -> void:
	var c := _combat(&"becchino", [&"doppia_pala"])
	_dummy(c, 5.0)
	var second := _dummy(c, 4.5, PI)
	var first := _dummy(c, 4.0, 1.0)
	var hits := _hits(c, TICK)
	eq(_uids(hits), [first.uid, second.uid])
	near(hits[0].amount, 30.0)
	near(hits[1].amount, 13.5)
	c.damage(first, 2.0 * HUGE_HP, &"becchino")
	c.state.growth[&"becchino"] = 1.0
	hits = _hits(c, 0.8)
	near(hits[0].amount, 45.0)
	near(hits[1].amount, 20.25, 0.001, "il 45% del colpo intero")
	eq(_hits(_with_dummy(&"becchino", [&"doppia_pala"]), TICK).size(), 1, "un solo nemico")


func test_fame_di_terra() -> void:
	var c := _combat(&"becchino", [&"fame_di_terra"])
	for case: Array in [[7.0, 0.02], [7.1, 0.02], [2.0, 0.04]]:
		_kill(c, _dummy(c, case[0]))
		near(c.state.growth[&"becchino"], case[1], 0.0001, "a %s m" % case[0])


func test_fossa_comune() -> void:
	var c := _combat(&"becchino", [&"fossa_comune"])
	var boss := _walker(c, 3.0, &"palombaro")
	var others: Array[Enemy] = []
	for i in 6:
		others.append(_walker(c, 3.5 + 0.1 * i))
	c.step()
	near(boss.stun_t, 2.0, 0.001, "boss")
	for i in 5:
		near(others[i].stun_t, 4.0)
	eq(others[5].stun_t, 0.0, "solo 6 in tutto")


func test_terzo_occhio() -> void:
	# Secondi sul primo bersaglio → colpo sul secondo, colpo sul terzo cambiato subito dopo.
	_stop_veggente_growth()
	for case: Array in [[1.2, 0.15, 0.125], [10.0, 0.5, 0.3]]:
		var c := _combat(&"veggente", [&"terzo_occhio"])
		var first := _dummy(c, 5.0)
		_hits(c, case[0])
		_kill(c, first)
		var second := _dummy(c, 4.0)
		var hits := _hits(c, 0.5)
		eq(hits.size(), 1)
		near(hits[0].amount, 22.0 * (1.0 + case[1]), 0.001, "metà del bonus")
		eq(second.hits_in_row, 1, "i colpi di seguito ripartono")
		_kill(c, second)
		_dummy(c, 4.0)
		hits = _hits(c, 1.0)
		near(hits[0].amount, 22.0 * (1.0 + case[2]), 0.001, "metà della metà più un colpo")
		near(hits[1].amount, 22.0 * (1.1 + case[2]), 0.001, "poi risale")
	Db.reset()


func test_sguardo_lungo() -> void:
	var amounts := _amounts(_hits(_with_dummy(&"veggente", [&"sguardo_lungo"]), 5.0))
	near(amounts[0], 22.0)
	near(amounts[1], 26.4)
	near(amounts[2], 30.8)
	near(amounts[5], 44.0)
	near(amounts[8], 44.0, 0.001, "tetto")


func test_presagio() -> void:
	_stop_veggente_growth()
	var c := _combat(&"veggente", [&"presagio"])
	var e := _dummy(c, 5.0)
	e.max_hp = 2.0 * HUGE_HP
	near(c.attacks.attack_rate(e), 2.0, 0.001, "metà esatta")
	e.hp = HUGE_HP + 1.0
	near(c.attacks.attack_rate(e), 2.6)
	e.hp = 2.0 * HUGE_HP
	near(_hits(c, 60.0).size(), 156, 0.0)
	e.hp = 0.9 * HUGE_HP
	near(_hits(c, 60.0).size(), 120, 0.0)
	Db.reset()


func test_cristallo() -> void:
	for case: Array in [[0.0, 6], [1.0, 8]]:
		var c := _combat(&"guardiano", [&"cristallo"])
		c.state.growth[&"guardiano"] = case[0]
		for i in 9:
			_dummy(c, 2.0 + 0.4 * i)
		eq(_hits(c, TICK).size(), case[1], "crescita %s" % case[0])


func test_stoppino() -> void:
	for case: Array in [[3.0, 0.8], [6.5, 0.4], [10.0, 0.0]]:
		var c := _with_dummy(&"guardiano", [&"stoppino_corto"], 2.0)
		c.state.light = case[0]
		near(_hits(c, TICK)[0].amount, 15.0 * (1.0 + case[1]), 0.001, "luce %s" % case[0])


func test_epitaffio() -> void:
	var c := _combat(&"becchino", [&"epitaffio"])
	c.state.growth[&"becchino"] = 1.0
	var first := _marked(c, 4.0)
	# Stessa distanza dal faro, ma a più di 2 m da chi esplode.
	var aside := _dummy(c, 4.0, 0.6)
	var inside := _dummy(c, 5.9)
	var outside := _dummy(c, 6.1)
	var crab := _dummy(c, 3.0, 0.0, &"granchio")
	inside.marked = true
	_kill(c, first)
	near(HUGE_HP - inside.hp, 20.0, 0.001, "nessun bonus")
	near(HUGE_HP - outside.hp, 0.0)
	near(HUGE_HP - aside.hp, 0.0, 0.001, "di lato")
	near(HUGE_HP - crab.hp, 17.0, 0.001, "la corazza vale")
	eq(_events(c, &"explosion").size(), 1)
	_kill(c, _dummy(c, 4.0))
	eq(_events(c, &"explosion").size(), 1, "senza Marchio")


func test_epitaffio_chain() -> void:
	var c := _combat(&"becchino", [&"epitaffio"])
	var line: Array[Enemy] = []
	for i in 3:
		line.append(_marked(c, 2.0 + 1.5 * i))
		line[i].hp = 20.0
	var last := _dummy(c, 6.5)
	_kill(c, line[0])
	eq(c.enemies.size(), 1)
	near(HUGE_HP - last.hp, 20.0)
	eq(_events(c, &"explosion").size(), 3)
	eq(c.state.stats.kill_times[1].size(), 3)


func test_epitaffio_before_split() -> void:
	var c := _combat(&"becchino", [&"epitaffio"])
	var parent := c.spawn(&"grappolo", 0.0, 4.0)
	parent.marked = true
	_kill(c, parent)
	eq(c.enemies.size(), 3)
	for larva in c.enemies:
		near(larva.hp, larva.max_hp, 0.001, "le larve nascono dopo")


func test_epitaffio_with_veggente() -> void:
	for cards: Array in [[&"epitaffio"], [&"epitaffio", &"faro_puntato"]]:
		for case: Array in [[1.0, 0], [23.0, 1]]:
			var c := _combat(&"veggente", cards)
			# Il Marchio non vale mentre la Veggente è attiva.
			var e := _marked(c, 4.0)
			e.hp = case[0]
			var other := _dummy(c, 5.0)
			other.hp = 0.5
			_hits(c, 0.55, false)
			ok(e.hp <= 0.0)
			eq(_events(c, &"explosion").size(), case[1], "salute %s" % case[0])


func test_nome_sulla_lapide() -> void:
	for id: StringName in [&"becchino", &"veggente"]:
		for case: Array in [[7.0, true, 0.05], [7.1, true, 0.0], [7.0, false, 0.0]]:
			var c := _combat(id, [&"nome_sulla_lapide"])
			# Così le Anime non si confondono con la carta.
			Db.override("personaggi.becchino.crescita.per_morte", 0.0)
			var e := _dummy(c, case[0])
			if id == &"veggente":
				e.hits_in_row = 2 if case[1] else 1
			else:
				e.marked = case[1]
			_kill(c, e)
			var expected := {&"becchino": case[2], &"veggente": case[2], &"guardiano": 0.0}
			for who: StringName in expected:
				near(c.state.growth[who], expected[who], 0.0001, "%s attivo, %s, %s" % [id, who, case])
			Db.reset()
	var c := _combat(&"becchino", [&"nome_sulla_lapide"])
	c.state.growth[&"veggente"] = 0.99
	_kill(c, _marked(c, 2.0))
	eq(c.state.growth[&"veggente"], 1.0, "barra piena")


func test_fossa_luminosa() -> void:
	var c := _combat(&"guardiano", [&"fossa_luminosa"])
	near(c.attacks.vulnerability(_dummy(c, 5.0)), 0.15, 0.001, "bloccato")
	var slowed := _walker(c, 2.5)
	var free := _walker(c, 5.5)
	c.step()
	near(c.attacks.vulnerability(slowed), 0.15, 0.001, "rallentato")
	near(c.attacks.vulnerability(free), 0.0, 0.001, "libero")
	c.state.upgrades[&"sale"] = 1
	c.step()
	near(c.attacks.vulnerability(free), 0.15, 0.001, "anche dal Sale")
	slowed.marked = true
	near(c.attacks.vulnerability(slowed), 0.35, 0.001, "si somma al Marchio")
	c = _with_dummy(&"becchino", [&"fossa_luminosa"])
	near(_hits(c, TICK)[0].amount, 30.0 * 1.15)
	near(_with_dummy(&"veggente", [&"fossa_luminosa"]).attacks.vulnerability(c.enemies[0]), 0.0)


func test_ultimo_metro() -> void:
	for case: Array in [
		[&"guardiano", 5.0, 3.9, 0.5], [&"guardiano", 5.1, 3.9, 0.2], [&"guardiano", 5.0, 4.5, 0.2],
		[&"becchino", 5.0, 3.9, 0.3], [&"becchino", 5.0, 4.5, 0.0], [&"veggente", 5.0, 3.9, 0.2],
	]:
		var c := _combat(case[0], [&"ultimo_metro"])
		c.state.light = case[1]
		var e := _walker(c, case[2])
		e.entered = true
		near(_speed(c, e), 1.0 - case[3], 0.001, str(case))


func test_faro_puntato() -> void:
	var c := _with_dummy(&"veggente", [&"faro_puntato"])
	var e := c.enemies[0]
	var amounts := _amounts(_hits(c, 1.2))
	near(amounts[0], 22.0)
	near(amounts[1], 28.6)
	near(amounts[2], 30.8)
	eq(e.hits_in_row, 3, "i colpi veri restano tre")
	# Esce e rientra: la serie ricomincia, il primo colpo è già stato dato.
	e.r = 9.0
	c.step()
	e.r = 5.0
	amounts = _amounts(_hits(c, 1.0))
	near(amounts[0], 22.0)
	near(amounts[1], 24.2, 0.001, "una volta sola per nemico")
	c = _combat(&"guardiano", [&"faro_puntato"], 5)
	c.state.light = 4.0
	_dummy(c, 2.0)
	_dummy(c, 3.0)
	amounts = _amounts(_hits(c, 1.05))
	eq(amounts.size(), 4)
	for i in 4:
		near(amounts[i], 15.0 * (2.68 if i < 2 else 1.68), 0.001, "colpo %d" % i)


func test_occhio_nel_buio() -> void:
	for id: StringName in [&"veggente", &"guardiano", &"becchino"]:
		for case: Array in [[7.4, true], [7.6, false]]:
			var c := _combat(id, [&"occhio_nel_buio"])
			var e := _dummy(c, case[0])
			_hits(c, 1.0)
			eq(e.hp < HUGE_HP, case[1] and id != &"becchino", "%s a %s m" % [id, case[0]])
			eq(e.lit, false, "resta al buio")
	var c := _combat(&"guardiano", [&"occhio_nel_buio"])
	_dummy(c, 5.0, PI, &"falena")
	c.step()
	var e := _dummy(c, 7.2)
	_kill(c, c.spawn(&"larva", 0.0, 1.0))
	_hits(c, 1.0)
	near(e.hp, HUGE_HP, 0.001, "conta la luce effettiva")


func test_every_synergy_works_both_ways() -> void:
	for card in Db.ids(&"carte"):
		if Db.card(card).tipo != &"sincronia":
			continue
		for id: StringName in Db.card(card).di:
			ok(_outcome(id, [card]) != _outcome(id, []), "%s con %s attivo" % [card, id])
		var third: StringName = Db.ids(&"personaggi").filter(
				func(id: StringName) -> bool: return id not in Db.card(card).di)[0]
		eq(_outcome(third, [card]), _outcome(third, []), "%s con %s attivo" % [card, third])


func test_olio_nero() -> void:
	near(_hits(_with_dummy(&"becchino", [&"olio_nero"]), TICK)[0].amount, 30.0 * 1.5)
	var c := _combat(&"becchino", [&"olio_nero"], 5)
	c.state.growth[&"becchino"] = 1.0
	_dummy(c, 4.0)
	near(_hits(c, TICK)[0].amount, 30.0 * 2.08, 0.001, "si somma agli altri")


func test_notte_corta() -> void:
	var c := _combat(&"becchino", [&"notte_corta"])
	near(c.spawn(&"naufrago", 0.0, 9.0).max_hp, 20.8)
	near(c.spawn(&"larva", 0.0, 9.0).hp, 8.0)
	near(c.spawn(&"palombaro", 0.0, 9.0).hp, 464.0)
	c.step()
	for i in 3:
		var e := c.enemies[i]
		near((e.prev_r - e.r) / TICK, [1.25, 1.5, 1.0][i], 0.001, e.kind)


func test_voci_nella_nebbia() -> void:
	var c := _with_dummy(&"becchino", [&"voci_nella_nebbia"])
	near(_hits(c, TICK)[0].amount, 30.0 * 0.85)
	var marked := _marked(c, 5.0)
	near(c.attacks.vulnerability(marked), 0.4)
	c.state.growth[&"veggente"] = 1.0
	near(c.attacks.vulnerability(marked), 0.5, 0.001, "limite")
	c = _combat(&"guardiano", [&"voci_nella_nebbia", &"olio_nero"])
	c.state.light = 4.0
	near(_speed(c, _walker(c, 2.9)), 0.6, 0.001, "Terra smossa")
	near(_events(c, &"hit")[0].amount, 15.0 * 1.95, 0.001, "la penalità si somma")


func test_occhi_chiusi() -> void:
	var c := _combat(&"guardiano", [&"occhi_chiusi"])
	c.state.hp = 50.0
	for i in 7:
		_kill(c, _dummy(c, 5.0))
		near(c.state.hp, 50.0 + floorf((i + 1) / 3.0), 0.001, "%d uccisi" % (i + 1))
	c.state.hp = 79.5
	for i in 2:
		_kill(c, _dummy(c, 5.0))
	near(c.state.hp, 80.0, 0.001, "entro il massimo")


func test_occhi_chiusi_counts_from_when_taken() -> void:
	var s := _state(&"becchino", 5)
	var c := Combat.new(s, {groups = [], boss = &""})
	for i in 2:
		_kill(c, _dummy(c, 5.0))
	s.round = 6
	_take(s, &"occhi_chiusi")
	s.hp = 50.0
	c = Combat.new(s, {groups = [], boss = &""})
	for i in 2:
		_kill(c, _dummy(c, 5.0))
		near(s.hp, 50.0, 0.001, "gli uccisi di prima non contano")
	# Il resto passa al round dopo, anche salvando.
	s = RunState.from_dict(s.to_dict())
	s.round = 7
	c = Combat.new(s, {groups = [], boss = &""})
	_kill(c, _dummy(c, 5.0))
	near(s.hp, 51.0)


func test_full_slow_cap() -> void:
	var c := _combat(&"guardiano", [&"ultimo_metro"])
	c.state.light = 5.0
	c.state.growth[&"becchino"] = 1.0
	var e := _walker(c, 2.9)
	near(_speed(c, e), 0.4, 0.001, "30% + 30%")
	# Luce ferma non può nascere col Guardiano attivo: qui serve solo a superare il limite.
	e.slow_entry_t = 1.0
	near(_speed(c, e), 0.4)
	near(e.slow, 0.6)


## Un combattimento vuoto con `id` attivo e le carte date. Il faro non può cadere.
func _combat(id: StringName, cards: Array, number := 1) -> Combat:
	var s := _state(id, number)
	_give(s, cards)
	s.hp = HUGE_HP
	return Combat.new(s, {groups = [], boss = &""})


func _with_dummy(id: StringName, cards: Array, r := 4.0) -> Combat:
	var c := _combat(id, cards)
	_dummy(c, r)
	return c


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


## Le Visioni cambierebbero il ritmo mentre lo si misura.
func _stop_veggente_growth() -> void:
	Db.override("personaggi.veggente.crescita.bonus_velocita", 0.0)


## Prende una carta come se fosse stata proposta.
func _take(s: RunState, id: StringName) -> void:
	s.offered.assign([id])
	Deck.take(s, id)


func _give(s: RunState, cards: Array) -> void:
	for id: StringName in cards:
		if Db.card(id).tipo == &"personaggio":
			s.char_card = id
		else:
			s.cards.append(id)


## Come finisce un combattimento sempre uguale, senza ciò che dice quali carte ci sono.
func _outcome(id: StringName, cards: Array) -> Dictionary:
	var s := _state(id, 9)
	# Luce stretta: i nemici arrivano vicino al faro, dove servono Ultimo metro e Nome sulla lapide.
	s.light = 4.0
	_give(s, cards)
	var c := Combat.new(s, RoundGen.generate(s))
	while not c.finished:
		c.step()
	return {t = c.t, hp = s.hp, growth = s.growth, stats = s.stats}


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


func _marked(c: Combat, r: float) -> Enemy:
	var e := _dummy(c, r)
	e.marked = true
	return e


func _kill(c: Combat, e: Enemy) -> void:
	c.damage(e, 2.0 * HUGE_HP, c.state.active())


## Velocità di un nemico nel prossimo passo, in m/s.
func _speed(c: Combat, e: Enemy) -> float:
	c.step()
	return (e.prev_r - e.r) / TICK


## I colpi dati avanzando di un certo tempo.
func _hits(c: Combat, seconds: float, clear := true) -> Array[Dictionary]:
	c.events.clear()
	for i in roundi(seconds / TICK):
		c.step()
	var hits := _events(c, &"hit")
	if clear:
		c.events.clear()
	return hits


func _amounts(hits: Array[Dictionary]) -> Array[float]:
	var amounts: Array[float] = []
	for hit in hits:
		amounts.append(hit.amount)
	return amounts


func _uids(hits: Array[Dictionary]) -> Array[int]:
	var uids: Array[int] = []
	for hit in hits:
		uids.append(hit.uid)
	return uids


func _events(c: Combat, type: StringName) -> Array[Dictionary]:
	return c.events.filter(func(event: Dictionary) -> bool: return event.type == type)
