extends BandsCase
## Le passive di chi aiuta: Mani dalla terra, Marchio e Risacca. Spec delle fasce, sezione 3.

## Chi ha la passiva → chi combatte, e dove: la fascia si attraversa con ogni luce che l'accende.
const PASSIVES: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
const EVENTS := {&"becchino": &"hands", &"veggente": &"mark", &"guardiano": &"wave"}


func test_only_in_support_and_only_if_lit() -> void:
	for id in PASSIVES:
		for active in HEROES:
			for mode: StringName in [&"stretta", &"media", &"larga"]:
				var c := _combat(active, mode)
				_still_fossa(c)
				var on: bool = active != id and Db.character(id).fascia in Bands.lit_in(mode)
				eq(Abilities.is_passive_on(c.state, id), on, "%s con %s, %s" % [id, active, mode])
				# Uno per fascia, anche dove con questa luce è buio.
				for r: float in PLACES.values():
					_dummy(c, r, r, false)
				c.step()
				eq(_events(c, EVENTS[id]).size(), 1 if on else 0, "%s con %s, %s" % [id, active, mode])
	eq(Abilities.is_passive_on(RunState.new_run(1), &"becchino"), false, "senza ordine non aiuta nessuno")


func test_hands_hold() -> void:
	for boss: bool in [false, true]:
		var c := _combat(&"veggente")
		var e := _walker(c, 4.02, &"palombaro" if boss else &"naufrago")
		var passive: Dictionary = Db.character(&"becchino").passiva
		var duration: float = passive.durata_boss_s if boss else passive.durata_s
		e.bands_entered.assign([&"centro", &"bordo"])
		while e.r > 4.0:
			c.step()
		var start := e.r
		eq(_events(c, &"hands").size(), 0)
		_advance(c, duration)
		near(e.r, start, 0.0001, "afferrato, boss: %s" % boss)
		eq(_events(c, &"hands"), [{type = &"hands", uid = e.uid, duration_s = duration}])
		c.step()
		ok(e.r < start, "poi riparte")


func test_hands_stop_attacks() -> void:
	var c := _combat(&"veggente")
	var e := _walker(c, Db.rules().nemici.contatto_m)
	_advance(c, Db.character(&"becchino").passiva.durata_s)
	eq(_events(c, &"tower_hit").size(), 0)
	c.step()
	eq(_events(c, &"tower_hit").size(), 1)
	eq(e.bands_entered, [&"cuore"])


## I tempi non si sommano e non si accorciano: vale il più lungo.
func test_longest_hold_wins() -> void:
	for left: float in [0.3, 2.5]:
		var c := _combat(&"veggente")
		var e := _walker(c, PLACES.cuore)
		e.stun_t = left
		c.step()
		near(e.stun_t, maxf(left, Db.character(&"becchino").passiva.durata_s) - TICK)


func test_mark_follows_everywhere() -> void:
	for kind: StringName in [&"naufrago", &"palombaro"]:
		var c := _combat(&"becchino")
		_still_fossa(c)
		var e := _walker(c, PLACES.bordo, kind)
		e.stun_t = 1000.0
		c.step()
		eq(c.is_marked(e), false, "sul Bordo non ancora")
		near(c.attacks.vulnerability(e), 0.0)
		e.r = PLACES.centro
		c.step()
		eq(_events(c, &"mark"), [{type = &"mark", uid = e.uid}])
		for r: float in PLACES.values():
			e.r = r
			c.step()
			eq([e.marked, c.is_marked(e)], [true, true], "%s a %s m" % [kind, r])
			near(c.attacks.vulnerability(e), Db.character(&"veggente").passiva.danno_subito)
		eq(_events(c, &"mark").size(), 1)


func test_wave_pushes_back() -> void:
	for boss: bool in [false, true]:
		var c := _combat(&"becchino")
		_still_fossa(c)
		var passive: Dictionary = Db.character(&"guardiano").passiva
		var push: float = passive.spinta_boss_m if boss else passive.spinta_m
		var e := _walker(c, 8.02, &"palombaro" if boss else &"naufrago")
		while _events(c, &"wave").is_empty():
			c.step()
		var event := _events(c, &"wave")[0]
		eq(event.uid, e.uid)
		near(event.push_m, push)
		var start := e.prev_r
		near(e.r - start, Db.rules().fasce.spinta_m_s * TICK, 0.0001, "si muove già nel passo in cui è entrato")
		while e.push_left_m > 0.0:
			var before := e.r
			c.step()
			ok(e.r > before, "non avanza finché è spinto")
		near(e.r, start + push, 0.001, "boss: %s" % boss)
		var turned := e.r
		c.step()
		ok(e.r < turned, "poi torna")
		_advance(c, 8.0)
		eq(_events(c, &"wave").size(), 1, "una volta sola")
		ok(Bands.at(e.r, c.light) != &"", "è rientrato")


## Chi fa scattare la Risacca indietreggia con chi gli sta vicino, dal buio o dal Centro ma non dal Cuore: ognuno
## quanto gli spetta, nello stesso passo.
func test_wave_takes_who_is_near() -> void:
	var c := _combat(&"becchino")
	_still_fossa(c)
	var passive: Dictionary = Db.character(&"guardiano").passiva
	var first := _dummy(c, 6.5, 0.0, false)
	var behind := _dummy(c, 6.4 + passive.vicino_m, 0.0, false)
	var ahead := _dummy(c, 5.0, 0.2, false)
	var boss := c.spawn(&"palombaro", 0.1, 8.5)
	var still := {}
	still["troppo lontano"] = _dummy(c, 6.6 + passive.vicino_m, 0.0, false)
	still["lontano di lato"] = _dummy(c, 8.5, 0.4, false)
	still["nel Cuore"] = _dummy(c, 3.9, 0.0, false)
	still["già spinto"] = _dummy(c, 7.0, 0.0, true)
	var places := {}
	for e in c.enemies:
		places[e] = e.r
	c.step()
	var pushes := {}
	for event in _events(c, &"wave"):
		pushes[event.uid] = event.push_m
	eq(pushes, {first.uid: passive.spinta_m, behind.uid: passive.spinta_m, ahead.uid: passive.spinta_m,
			boss.uid: passive.spinta_boss_m})
	for e: Enemy in [first, behind, ahead, boss]:
		near(e.r - places[e], Db.rules().fasce.spinta_m_s * TICK, 0.0001, "si muovono insieme")
	for why: String in still:
		eq(still[why].r, places[still[why]], why)


## Un gruppo indietreggia una volta sola: chi è già stato spinto con gli altri, entrando non lo è di nuovo. Chi
## arriva molto dopo fa scattare un'onda sua.
func test_a_group_goes_back_once() -> void:
	var c := _combat(&"becchino")
	_still_fossa(c)
	var group: Array[int] = []
	for i in 4:
		group.append(_walker(c, 8.1 + 0.6 * i).uid)
	var late := _walker(c, 13.0)
	# Passo → chi è stato spinto.
	var waves := {}
	while late.r > 6.0:
		c.events.clear()
		c.step()
		var uids := _events(c, &"wave").map(func(event: Dictionary) -> int: return event.uid)
		if not uids.is_empty():
			waves[c.tick] = uids
	eq(waves.values(), [group, [late.uid]])
	for e in c.enemies:
		ok(e.r < c.light, "sono entrati tutti")


## Chi è oltre il limite dal faro non si può spingere: non conta, e la sua onda l'avrà quando entra.
func test_who_is_too_far_keeps_his_wave() -> void:
	var c := _combat(&"becchino")
	_still_fossa(c)
	c.state.upgrades[&"lente"] = Db.COST_COUNT
	var first := _dummy(c, 9.9, 0.0, false)
	var far := _dummy(c, Db.rules().limiti.risacca_fino_a_m + 0.5, 0.0, false)
	c.step()
	eq(_events(c, &"wave").map(func(event: Dictionary) -> int: return event.uid), [first.uid])
	far.r = 9.0
	c.step()
	eq(_events(c, &"wave").map(func(event: Dictionary) -> int: return event.uid), [first.uid, far.uid])


func test_wave_speed_comes_from_the_data() -> void:
	Db.override("regole.fasce.spinta_m_s", 4)
	var c := _combat(&"becchino")
	_still_fossa(c)
	var e := _walker(c, PLACES.bordo)
	c.step()
	near(e.r, PLACES.bordo + 0.2, 0.0001, "4 m/s per un passo")
	Db.reset()


## Chi è bloccato si spinge lo stesso, e intanto il suo blocco scade. Spinto, non colpisce il faro.
func test_wave_on_a_held_enemy() -> void:
	var c := _combat(&"becchino")
	_still_fossa(c)
	var e := _walker(c, PLACES.bordo)
	e.stun_t = 0.1
	var push: float = Db.character(&"guardiano").passiva.spinta_m
	var ticks := ceili(push / (Db.rules().fasce.spinta_m_s * TICK) - Combat.EPSILON)
	for i in ticks:
		c.step()
	near(e.r, PLACES.bordo + push)
	ok(e.stun_t <= Combat.EPSILON, "il blocco è scaduto mentre si muoveva")
	c.step()
	ok(e.r < PLACES.bordo + push, "libero")
	# Una Polena sul Bordo avrebbe già l'attacco pronto.
	c = _combat(&"becchino")
	_still_fossa(c)
	_walker(c, c.light - Db.enemy(&"polena").arresto_m, &"polena")
	for i in ticks:
		c.step()
	eq(_events(c, &"tower_hit").size(), 0)


## Uscire e rientrare, o la luce che si accorcia e si riallarga, non fanno scattare nulla un'altra volta.
func test_once_for_each_enemy() -> void:
	for active in HEROES:
		var c := _combat(active)
		_still_fossa(c)
		var e := _dummy(c, PLACES.bordo, 0.0, false)
		for turn in 3:
			for r: float in [7.0, 5.0, 3.0, 9.0, 3.0, 5.0, 7.0]:
				e.r = r
				e.push_left_m = 0.0
				c.step()
		for id in PASSIVES:
			eq(_events(c, EVENTS[id]).size(), 0 if id == active else 1, "%s con %s attivo" % [EVENTS[id], active])


## Il Soffio accorcia e riallarga: chi sta sul confine cambia fascia più volte, l'effetto è uno.
func test_shrinking_light_does_not_repeat() -> void:
	for active in HEROES:
		var c := _combat(active)
		_still_fossa(c)
		var data := Db.boss(&"soffio")
		var boss := c.spawn(&"soffio", PI, 14.0)
		boss.stun_t = 1000.0
		# È già entrato, e respira anche se resta lontano. Nessuno gli spezza il fiato.
		boss.entered = true
		# A 5,5 m è nel Centro con la luce piena, sul Bordo con quella accorciata; a 7 m resta al buio.
		var middle := _dummy(c, 5.5, 0.0, false)
		var outer := _dummy(c, 7.0, 1.0, false)
		var seen := {}
		for i in roundi(3.6 * data.accorcia_ogni_s / TICK):
			for e: Enemy in [middle, outer]:
				e.r = 5.5 if e == middle else 7.0
				e.push_left_m = 0.0
			c.step()
			seen[Bands.at(5.5, c.light)] = true
		eq(seen.keys(), [&"centro", &"bordo"], "la luce si è mossa davvero")
		eq(middle.bands_entered, [&"centro", &"bordo"])
		eq(outer.bands_entered, [&"bordo"])
		eq(_events(c, &"leave").size() >= 2, true, "è uscito e rientrato")
		for id: StringName in [&"veggente", &"guardiano"]:
			var expected := 0 if id == active else 1 if id == &"veggente" else 2
			eq(_events(c, EVENTS[id]).size(), expected, "%s con %s attivo" % [EVENTS[id], active])


## La Falena toglie luce proprio mentre qualcuno sta sul confine.
func test_moth_shrinks_the_light_over_someone() -> void:
	var c := _combat(&"becchino")
	_still_fossa(c)
	var e := _dummy(c, 7.8, 0.0, false)
	c.step()
	eq(_events(c, &"wave").size(), 1)
	e.push_left_m = 0.0
	e.r = 7.8
	var moth := c.spawn(&"falena", PI, 7.0)
	# Il Becchino la colpirebbe a morte prima che accorci la luce.
	moth.hp = HUGE_HP
	moth.max_hp = HUGE_HP
	moth.bands_entered.assign(Bands.ALL)
	moth.stun_t = 1000.0
	_advance(c, 0.1)
	eq(e.lit, false, "la luce si è ritirata")
	_kill(c, moth)
	_advance(c, 0.1)
	eq(e.lit, true)
	eq(_events(c, &"wave").size(), 1)


## Nata dentro una fascia, anche mentre un'altra muore nello stesso passo, una larva conta come entrata.
func test_newborn_larvae_enter_where_they_are_born() -> void:
	var c := _combat(&"veggente")
	var parent := c.spawn(&"grappolo", 0.0, PLACES.cuore)
	parent.hp = 1.0
	parent.bands_entered.assign(Bands.ALL)
	c.step()
	eq(c.enemies.map(func(e: Enemy) -> StringName: return e.kind), [&"larva", &"larva", &"larva"])
	eq(_events(c, &"hands").size(), 0, "nascono a fine passo")
	var places := c.enemies.map(func(e: Enemy) -> float: return e.r)
	c.step()
	eq(_events(c, &"hands").size(), 3)
	eq(c.enemies.map(func(e: Enemy) -> float: return e.r), places, "afferrate prima di muoversi")
	eq(c.enemies.map(func(e: Enemy) -> Array: return e.bands_entered), [[&"cuore"], [&"cuore"], [&"cuore"]])


## Il Banco e le esplosioni cambiano l'elenco dei nemici in ogni momento del passo.
func test_enemies_can_come_and_go_in_the_same_step() -> void:
	var c := _combat(&"becchino", &"larga", [&"epitaffio"])
	for i in 12:
		var e := c.spawn(&"grappolo", 0.02 * i, 3.0 + 0.4 * i)
		e.hp = 1.0
	while not c.enemies.is_empty():
		c.step()
	eq(c.finished, true)
	for type: StringName in [&"wave", &"mark"]:
		var uids := _events(c, type).map(func(event: Dictionary) -> int: return event.uid)
		var once := {}
		for uid: int in uids:
			once[uid] = true
		eq(once.size(), uids.size(), "%s: mai due volte" % type)
		ok(not uids.is_empty(), type)


func test_strength_and_bar_multiply() -> void:
	var limits: Dictionary = Db.rules().limiti
	var full: float = Db.rules().crescita.passiva_piena
	for mode: StringName in [&"stretta", &"media", &"larga"]:
		for growth: float in [0.0, 1.0]:
			var s := _combat(&"becchino", mode).state
			for id in HEROES:
				s.growth[id] = growth
			var force := Bands.strength(mode) * (full if growth == 1.0 else 1.0)
			var label := "%s, barra %s" % [mode, growth]
			var hands: Dictionary = Db.character(&"becchino").passiva
			near(Abilities.hands_s(s, false), minf(limits.mani_s, hands.durata_s * force), 0.001, label)
			near(Abilities.hands_s(s, true), minf(limits.mani_s, hands.durata_boss_s * force), 0.001, label)
			var wave: Dictionary = Db.character(&"guardiano").passiva
			near(Abilities.push_m(s, false), minf(limits.risacca_m, wave.spinta_m * force), 0.001, label)
			near(Abilities.push_m(s, true), minf(limits.risacca_m, wave.spinta_boss_m * force), 0.001, label)
			near(Abilities.passive_vulnerability(s, &"veggente"),
					minf(limits.danno_subito, Db.character(&"veggente").passiva.danno_subito * force), 0.001, label)


## Il caso più forte che si può avere davvero in campo.
func test_hard_limits() -> void:
	var limits: Dictionary = Db.rules().limiti
	var c := _combat(&"veggente", &"stretta", [&"voci_nella_nebbia"])
	c.state.growth[&"becchino"] = 1.0
	var held := _dummy(c, PLACES.cuore, 0.0, false)
	c.step()
	eq(_events(c, &"hands")[0].duration_s, limits.mani_s)
	near(held.stun_t, limits.mani_s - TICK)
	c = _combat(&"becchino", &"media", [&"voci_nella_nebbia"])
	_still_fossa(c)
	c.state.growth[&"guardiano"] = 1.0
	var pushed := _dummy(c, 5.0, 0.0, false)
	c.step()
	near(_events(c, &"wave")[0].push_m, limits.risacca_m)
	_advance(c, 2.0)
	near(pushed.r, 5.0 + limits.risacca_m)
	# Con la Lente al massimo il Bordo arriva a 10 m: la spinta intera passerebbe i 12.
	c = _combat(&"becchino", &"larga", [&"voci_nella_nebbia"])
	_still_fossa(c)
	c.state.growth[&"guardiano"] = 1.0
	c.state.upgrades[&"lente"] = Db.COST_COUNT
	pushed = _walker(c, 9.9)
	c.step()
	near(_events(c, &"wave")[0].push_m, limits.risacca_fino_a_m - 9.9)
	var farthest := 0.0
	for i in 100:
		c.step()
		farthest = maxf(farthest, pushed.r)
	near(farthest, limits.risacca_fino_a_m, 0.0001)
	ok(pushed.r < farthest, "al limite non resta fermo")


## La Fossa bloccherebbe chi qui si misura.
func _still_fossa(c: Combat) -> void:
	c.attacks._fossa_t = 1e6


## La Risacca lo riporta al buio nello stesso passo in cui entra: lì nessuno può colpirlo o bloccarlo.
func test_pushed_into_the_dark_is_out_of_reach() -> void:
	for active: StringName in [&"becchino", &"veggente"]:
		for mode: StringName in [&"media", &"larga"]:
			var c := _combat(active, mode)
			var e := _walker(c, c.light + 0.5)
			var label := "%s, %s" % [active, mode]
			var pushed := false
			var reached := false
			for i in 200:
				c.events.clear()
				c.step()
				pushed = pushed or not _events(c, &"wave").is_empty()
				var touched := _events(c, &"hit") + _events(c, &"fossa")
				reached = reached or not touched.is_empty()
				if e.r > c.light:
					eq(touched, [], "%s: a %.2f m, luce %.2f" % [label, e.r, c.light])
			ok(pushed, label + ": la Risacca è scattata")
			ok(reached, label + ": tornato alla luce lo colpiscono")
