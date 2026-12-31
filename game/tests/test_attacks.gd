extends TestCase
## I valori attesi sono quelli della spec, sezione 5.

const TICK := Combat.TICK
const HUGE_HP := 1e6


func test_becchino_hits_nearest() -> void:
	var c := _combat(&"becchino")
	# Sul Bordo, che non è suo: qui niente bonus di fascia, che ha i suoi test in test_bands.
	var far := _dummy(c, 5.5)
	var near_one := _dummy(c, 5.0, PI)
	var hero := Db.character(&"becchino")
	var hits := _hits(c, 8.05)
	eq(hits.size(), 1 + floori(8.0 * hero.colpi_s), "il primo subito")
	near(hits[0].t, 0.0)
	for hit in hits:
		eq(hit.uid, near_one.uid)
		near(hit.amount, hero.danno)
	near(far.hp, HUGE_HP)
	near(c.state.stats.damage_by_char[&"becchino"], hero.danno * hits.size())


func test_becchino_growth_and_level() -> void:
	var hero := Db.character(&"becchino")
	var full: float = hero.crescita.bonus_danno
	var c := _combat(&"becchino")
	_dummy(c, 5.0)
	c.state.growth[&"becchino"] = 0.5
	near(_hits(c, TICK)[0].amount, hero.danno * (1.0 + 0.5 * full))
	c = _combat(&"becchino", 5)
	c.state.growth[&"becchino"] = 1.0
	_dummy(c, 5.0)
	near(_hits(c, TICK)[0].amount, hero.danno * (1.0 + full + 4 * Db.rules().crescita.bonus_per_round), 0.001,
			"crescita e round si sommano")


func test_anime() -> void:
	var c := _combat(&"becchino")
	# Quante morti utili fin lì: con luce Media ognuna vale di più.
	var gain: float = Db.character(&"becchino").crescita.per_morte * Bands.strength(&"media")
	for case: Array in [[&"naufrago", 4.0, 1], [&"larva", 1.0, 2], [&"naufrago", 4.1, 2]]:
		c.damage(c.spawn(case[0], 0.0, case[1]), 1000.0, &"becchino")
		near(c.state.growth[&"becchino"], case[2] * gain, 0.0001, "%s a %s m" % [case[0], case[1]])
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
	var hero := Db.character(&"veggente")
	var step: float = hero.danno * hero.abilita.per_colpo
	near(amounts[0], hero.danno)
	near(amounts[1], hero.danno + step)
	near(amounts[2], hero.danno + 2.0 * step)
	for i in [-2, -1]:
		near(amounts[i], hero.danno * (1.0 + hero.abilita.bonus_max), 0.001, "tetto")
	eq(first.hits_in_row, amounts.size())
	eq(c.attacks.focus_stacks, amounts.size())
	var second := _dummy(c, 4.0)
	c.damage(first, 2.0 * HUGE_HP, &"veggente")
	c.events.clear()
	var hits := _hits(c, 0.9)
	eq(hits[0].uid, second.uid)
	near(hits[0].amount, hero.danno, 0.001, "bersaglio nuovo")
	near(hits[1].amount, hero.danno + step)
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


## Chi sta già colpendo il faro viene prima di chi fissa e di chi ha più salute, larve comprese.
func test_veggente_first_hits_who_bites() -> void:
	var contact: float = Db.rules().nemici.contatto_m
	var c := _combat(&"veggente")
	var strong := _dummy(c, 5.0)
	_hits(c, 1.2)
	eq(c.attacks.focus_stacks, 3)
	var close := _dummy(c, contact + 0.1, PI, &"larva")
	for hit in _hits(c, 1.2):
		eq(hit.uid, strong.uid, "vicino al faro, ma non lo colpisce ancora")
	var stacks := c.attacks.focus_stacks
	close.r = contact
	close.hp = 1.0
	var hits := _hits(c, 1.0)
	eq([hits[0].uid, hits[1].uid], [close.uid, strong.uid], "morta la larva torna da chi ha più salute")
	near(hits[0].amount, Db.character(&"veggente").danno, 0.001, "cambiando bersaglio la serie riparte")
	ok(stacks > c.attacks.focus_stacks)


## Una volta su uno che colpisce il faro ci resta finché muore, anche se ne arrivano altri più in salute.
func test_veggente_stays_on_who_bites() -> void:
	var contact: float = Db.rules().nemici.contatto_m
	var c := _combat(&"veggente")
	var first := _dummy(c, contact, 0.0, &"larva")
	eq(_hits(c, TICK)[0].uid, first.uid)
	var second := _dummy(c, contact, PI)
	second.hp = 3.0 * HUGE_HP
	_dummy(c, 4.0).hp = 5.0 * HUGE_HP
	for hit in _hits(c, 3.0):
		eq(hit.uid, first.uid)
	c.damage(first, 2.0 * HUGE_HP, &"veggente")
	eq(_hits(c, 0.5)[0].uid, second.uid, "poi l'altro che lo colpisce")


## L'ordine del giocatore vale più di chi colpisce il faro.
func test_veggente_obeys_before_who_bites() -> void:
	var c := _combat(&"veggente")
	var far := _dummy(c, 5.0)
	var biting := _dummy(c, Db.rules().nemici.contatto_m, PI)
	eq(_hits(c, TICK)[0].uid, biting.uid)
	c.attacks.obey({kind = &"target", uid = far.uid})
	for hit in _hits(c, 3.0):
		eq(hit.uid, far.uid)
	c.attacks.obey({kind = &"auto"})
	eq(_hits(c, 0.5)[0].uid, biting.uid, "in automatico torna da chi colpisce il faro")


## La Polena lancia da lontano: finché non è a contatto non passa davanti.
func test_veggente_ignores_who_throws_from_afar() -> void:
	var c := _combat(&"veggente")
	var strong := _dummy(c, 3.0)
	strong.hp = 2.0 * HUGE_HP
	_dummy(c, 5.0, PI, &"polena")
	eq(_hits(c, TICK)[0].uid, strong.uid)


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
	near(_hits(c, 0.5)[0].amount, Db.character(&"veggente").danno)


func test_visioni() -> void:
	var c := _combat(&"veggente")
	# Nel Centro, che c'è solo con la Larga.
	c.state.light_mode = &"larga"
	var per_hit: float = Db.character(&"veggente").crescita.per_colpo * Bands.strength(&"larga")
	var e := _dummy(c, 5.0)
	_hits(c, TICK)
	eq(c.state.growth[&"veggente"], 0.0, "il primo colpo non conta")
	_hits(c, 1.0)
	near(c.state.growth[&"veggente"], 2.0 * per_hit, 0.0001)
	c.damage(e, 2.0 * HUGE_HP, &"veggente")
	_dummy(c, 5.0)
	_hits(c, 0.5)
	near(c.state.growth[&"veggente"], 2.0 * per_hit + Abilities.visioni_per_death(c.state), 0.0001,
			"la morte, e il primo sul bersaglio nuovo che non conta")
	_hits(c, 60.0)
	eq(c.state.growth[&"veggente"], 1.0)


## A barra piena il premio è quello degli altri eroi, a metà è metà, e attacca al ritmo di sempre.
func test_visioni_reward() -> void:
	var hero := Db.character(&"veggente")
	for id in Db.ids(&"personaggi"):
		eq(hero.crescita.bonus_danno, Db.character(id).crescita.bonus_danno, id)
	for bar: float in [0.0, 0.5, 1.0]:
		var c := _combat(&"veggente")
		c.state.growth[&"veggente"] = bar
		_dummy(c, 5.0)
		near(c.attacks.attack_rate(), hero.colpi_s)
		near(_hits(c, TICK)[0].amount, hero.danno * (1.0 + bar * hero.crescita.bonus_danno), 0.001, "barra %s" % bar)


## Chi lei ha colpito e muore nella sua fascia vale anche se è morto subito, chiunque l'abbia finito.
func test_visioni_from_deaths() -> void:
	# Un altro valore da quello dei colpi, così non si confondono.
	Db.override("personaggi.veggente.crescita.per_morte", 0.07)
	# Metri, colpito da lei, chi lo finisce → se la barra sale.
	for case: Array in [[5.0, true, &"veggente", true], [5.0, true, &"becchino", true], [5.0, false, &"veggente", false],
			[5.0, false, &"becchino", false], [3.0, true, &"veggente", false], [7.0, true, &"veggente", false]]:
		var c := _combat(&"veggente")
		c.state.light_mode = &"larga"
		# Chi non riceve colpi non fa avanzare il tempo: senza, la luce sarebbe ancora Media.
		c.refresh_light()
		var e := _dummy(c, case[0])
		if case[1]:
			eq(_hits(c, TICK).size(), 1)
		c.damage(e, 2.0 * HUGE_HP, case[2])
		near(c.state.growth[&"veggente"], Abilities.visioni_per_death(c.state) if case[3] else 0.0, 0.0001, str(case))
	# Il colpo che uccide è anche il primo.
	var c := _combat(&"veggente")
	c.state.light_mode = &"larga"
	_dummy(c, 5.0).hp = 1.0
	_hits(c, TICK)
	near(c.state.growth[&"veggente"], 0.07, 0.0001, "morto al primo colpo")
	c = _combat(&"veggente")
	c.state.light_mode = &"larga"
	var boss := _dummy(c, 5.0, 0.0, &"palombaro")
	_hits(c, TICK)
	# La prima volta il Palombaro non muore: torna.
	boss.act = 1
	c.damage(boss, 2.0 * HUGE_HP, &"veggente")
	near(c.state.growth[&"veggente"], 0.07, 0.0001, "i boss contano come gli altri")
	# Colpito prima, poi lei ne ha fissato un altro.
	c = _combat(&"veggente")
	c.state.light_mode = &"larga"
	var left := _dummy(c, 5.0)
	_hits(c, 1.0)
	var before: float = c.state.growth[&"veggente"]
	c.attacks._set_focus(null)
	c.damage(left, 2.0 * HUGE_HP, &"veggente")
	near(c.state.growth[&"veggente"] - before, 0.07, 0.0001, "la serie è finita, il colpo resta")
	# Presagio le dà anche il Bordo, con la forza della luce.
	c = _combat(&"veggente")
	c.state.char_card = &"presagio"
	_dummy(c, 5.0).hp = 1.0
	_hits(c, TICK)
	near(c.state.growth[&"veggente"], 0.07 * Bands.strength(&"media"), 0.0001, "sul Bordo con Presagio")
	c = _combat(&"becchino")
	c.state.light_mode = &"larga"
	_dummy(c, 5.0).hp = 1.0
	_hits(c, TICK)
	eq(c.state.growth[&"veggente"], 0.0, "solo mentre combatte")
	Db.reset()


func test_guardiano_pierces_line() -> void:
	var hero := Db.character(&"guardiano")
	# Barra → nemici in più: si contano solo quelli interi.
	for case: Array in [[0.0, 0], [0.49, 0], [0.5, 1], [1.0, 2]]:
		var c := _combat(&"guardiano")
		c.state.growth[&"guardiano"] = case[0]
		var line: Array[Enemy] = []
		# Creati dal più lontano: conta la distanza, non l'ordine di arrivo.
		for r: float in [5.5, 5.0, 4.5, 4.0, 3.5, 3.0]:
			line.push_front(_dummy(c, r))
		var hits := _hits(c, TICK)
		eq(hits.map(func(h: Dictionary) -> int: return h.uid),
				line.slice(0, hero.nemici + case[1]).map(func(e: Enemy) -> int: return e.uid), "crescita %s" % case[0])


func test_guardiano_beam_width() -> void:
	for case: Array in [[3.5, 0.6, false], [3.5, 0.4, true], [-3.5, 0.0, false], [-3.5, 0.4, false]]:
		var c := _combat(&"guardiano")
		_dummy(c, 3.0, 1.0)
		var position := Vector2(case[0], case[1])
		var other := _dummy(c, position.length(), 1.0 + position.angle())
		_hits(c, TICK)
		eq(other.hp < HUGE_HP, case[2], "a %s m di lato, %s avanti" % [case[1], case[0]])


## Chi accorcia la luce sposta il Bordo, ma la forza resta quella della luce scelta.
func test_strength_of_the_chosen_light() -> void:
	var c := _combat(&"guardiano")
	var amount: float = Db.character(&"guardiano").danno \
			* (1.0 + Db.rules().fasce.bonus_danno * Bands.strength(&"media"))
	var e := _dummy(c, 5.8)
	_dummy(c, 5.0, PI, &"falena")
	near(_hits(c, TICK)[0].amount, amount)
	_advance(c, 0.5)
	near(c.light, c.state.light - Db.enemy(&"falena").accorcia_m)
	eq(e.lit, false)
	near(_hits(c, 1.0)[0].amount, amount)


func test_guardiano_growth() -> void:
	var c := _combat(&"guardiano")
	c.state.growth[&"guardiano"] = 1.0
	_dummy(c, 2.0)
	var hero := Db.character(&"guardiano")
	near(_hits(c, TICK)[0].amount, hero.danno * (1.0 + hero.crescita.bonus_danno))


func test_attack_speed_not_rounded() -> void:
	var c := _combat(&"veggente")
	c.state.cards.append(&"vetro_incrinato")
	_dummy(c, 5.0)
	var rate: float = Db.character(&"veggente").colpi_s * (1.0 + Db.card(&"vetro_incrinato").bonus_velocita)
	near(c.attacks.attack_rate(), rate)
	near(_hits(c, 60.0).size(), 60.0 * rate, 1.0)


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
	var limits: Dictionary = Db.rules().limiti
	eq(c.attacks.multiplier(5.0), limits.moltiplicatore_colpo)
	near(c.attacks.multiplier(0.5), 1.5)
	eq(c.attacks.multiplier(0.0), 1.0)
	Db.override("personaggi.veggente.passiva.danno_subito", 0.9)
	Db.override("personaggi.becchino.crescita.bonus_danno", 9.0)
	c.state.growth[&"becchino"] = 1.0
	c.state.light_mode = &"larga"
	_dummy(c, 5.0).marked = true
	near(_hits(c, TICK)[0].amount, Db.character(&"becchino").danno * limits.moltiplicatore_colpo
			* (1.0 + limits.danno_subito), 0.001, "entrambi i limiti")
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


func test_mark_only_in_support() -> void:
	var mark: float = Db.character(&"veggente").passiva.danno_subito
	for case: Array in [[0.0, mark], [1.0, mark * Db.rules().crescita.passiva_piena]]:
		var c := _combat(&"becchino")
		c.state.light_mode = &"larga"
		c.state.growth[&"veggente"] = case[0]
		var marked := _dummy(c, 5.0)
		marked.marked = true
		near(c.attacks.vulnerability(marked), case[1])
		near(_hits(c, TICK)[0].amount, Db.character(&"becchino").danno * (1.0 + case[1]))
		near(c.attacks.vulnerability(_dummy(c, 5.5)), 0.0, 0.001, "senza Marchio")
	var active := _combat(&"veggente")
	active.state.light_mode = &"larga"
	var target := _dummy(active, 4.0)
	target.marked = true
	near(active.attacks.vulnerability(target), 0.0)
	near(_hits(active, TICK)[0].amount, Db.character(&"veggente").danno, 0.001, "veggente attiva")


func test_disabled() -> void:
	for id: StringName in [&"becchino", &"veggente", &"guardiano"]:
		var c := _combat(id)
		c.attackers_enabled = false
		c.state.light_mode = &"larga"
		var e := _walker(c, 2.9)
		e.bands_entered.clear()
		e.marked = true
		_advance(c, 1.0)
		eq(_events(c, &"hit").size() + _events(c, &"fossa").size(), 0)
		near(e.r, 2.9 - e.data.velocita, 0.001, "nessuno lo trattiene")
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
	return Combat.new(s, {groups = [], bosses = []})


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
	s.light_mode = &"media"
	return s


## Un nemico che cammina e non muore.
func _walker(c: Combat, r: float, kind := &"naufrago") -> Enemy:
	var e := c.spawn(kind, 0.0, r)
	e.hp = HUGE_HP
	# Ha già attraversato ogni fascia: qui le passive non lo toccano, hanno i loro test in test_passives.
	e.bands_entered.assign(Bands.ALL)
	return e


## Un nemico fermo che non muore.
func _dummy(c: Combat, r: float, angle := 0.0, kind := &"naufrago") -> Enemy:
	var e := c.spawn(kind, angle, r)
	e.hp = HUGE_HP
	e.stun_t = 1000.0
	e.bands_entered.assign(Bands.ALL)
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
