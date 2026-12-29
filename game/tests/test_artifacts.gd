extends BandsCase
## Cosa fa ogni artefatto in combattimento, i suoi limiti e quando scatta da solo. Offerta e salvataggi stanno
## in test_artifact_offer.


func test_campana_pushes_who_is_in_the_heart() -> void:
	var c := _with(&"campana", &"veggente")
	c.attackers_enabled = false
	var near_one := _dummy(c, 1.0)
	var boss := _boss(c, 3.0)
	var outside := _dummy(c, 5.0)
	eq(c.use_artifact(), true)
	eq(c.artifact_used, true)
	_advance(c, 1.0)
	near(near_one.r, 3.0)
	near(boss.r, 4.0)
	near(outside.r, 5.0)
	eq(_events(c, &"artifact"), [{type = &"artifact", uid = 0, id = &"campana", alone = false}])


## Chi colpiva il faro smette finché è spinto, e poi deve tornare.
func test_campana_interrupts_the_attack() -> void:
	var hits := []
	for used: bool in [false, true]:
		var c := _with(&"campana", &"veggente")
		c.attackers_enabled = false
		_walker(c, 0.5)
		_advance(c, 1.0)
		if used:
			eq(c.use_artifact(), true)
		c.events.clear()
		_advance(c, 2.0)
		hits.append(_events(c, &"tower_hit").size())
	ok(hits[0] > 0)
	eq(hits[1], 0)


## Mai oltre il limite dal faro, e due spinte insieme non si sommano.
func test_campana_limits() -> void:
	Db.override("regole.limiti.risacca_fino_a_m", 4.0)
	var c := _with(&"campana", &"veggente")
	c.attackers_enabled = false
	var e := _dummy(c, 3.0)
	c.use_artifact()
	_advance(c, 1.0)
	near(e.r, 4.0)
	Db.reset()
	c = _with(&"campana", &"veggente")
	c.attackers_enabled = false
	e = _dummy(c, 3.0)
	e.push_left_m = 1.0
	c.use_artifact()
	near(e.push_left_m, 2.0)
	e = _dummy(c, 3.0)
	e.push_left_m = 2.5
	c.push(e, 2.0)
	near(e.push_left_m, 2.5, 0.001, "una spinta più lunga resta")


## Anche le larve nate nel Cuore. Chi è respinto fino al Bordo non fa scattare una Risacca già avuta.
func test_campana_and_larvae() -> void:
	var c := _with(&"campana", &"veggente", &"media")
	var larva := c.spawn(&"larva", 0.0, 2.5)
	larva.max_hp = HUGE_HP
	larva.hp = HUGE_HP
	larva.bands_entered.assign([&"bordo", &"cuore"])
	eq(c.use_artifact(), true)
	_advance(c, 0.3)
	ok(larva.r > 4.0, str(larva.r))
	eq(_events(c, &"wave").size(), 0)


## La spinta della Campana non è la Risacca: chi non l'ha ancora avuta la fa scattare quando arriva al Bordo.
func test_campana_does_not_use_up_the_wave() -> void:
	var c := _with(&"campana", &"veggente", &"media")
	var larva := c.spawn(&"larva", 0.0, 2.5)
	larva.max_hp = HUGE_HP
	larva.hp = HUGE_HP
	c.step()
	eq(c.use_artifact(), true)
	_advance(c, 0.5)
	eq(_events(c, &"wave").map(_uid), [larva.uid])


## Per 4 s si colpisce fino a 1,5 m oltre la luce, senza bonus e senza barra.
func test_razzo_reaches_the_dark() -> void:
	for hero in HEROES:
		var c := _with(&"razzo", hero, &"stretta")
		var dark := _dummy(c, 5.4)
		_dummy(c, 5.6, PI)
		eq(_hits(c), [], "%s: prima no" % hero)
		eq(c.use_artifact(), true)
		var hits := _hits(c)
		eq(hits.map(func(e: Dictionary) -> int: return e.uid), [dark.uid], hero)
		near(hits[0].amount, Db.character(hero).danno, 0.001, "%s: nessun bonus" % hero)
		_advance(c, 3.9)
		ok(c.is_artifact_on(&"razzo"))
		ok(c.attacks.can_hit(dark))
		_kill(c, dark)
		near(c.state.growth[hero], 0.0, 0.001, "%s: nessuna barra" % hero)
		_advance(c, TICK)
		eq(c.is_artifact_on(&"razzo"), false)
		_dummy(c, 5.4)
		_advance(c, 1.0)
		eq(_events(c, &"hit").filter(func(e: Dictionary) -> bool: return e.uid > dark.uid), [], "finito")


## La Fossa resta alla luce: al buio non la si vedrebbe.
func test_razzo_does_not_move_the_fossa() -> void:
	var c := _with(&"razzo", &"becchino", &"stretta")
	var dark := _dummy(c, 5.5)
	c.use_artifact()
	_advance(c, 1.0)
	eq(dark.stun_t, 0.0)
	eq(_events(c, &"fossa"), [])
	ok(c.attacks.fossa_ready())


## Con Occhio nel buio le due distanze si sommano: il Razzo serve anche a chi ha la carta.
func test_razzo_and_occhio_nel_buio() -> void:
	var c := _with(&"razzo", &"veggente", &"stretta", [&"occhio_nel_buio"])
	near(c.attacks.beyond_light_m(), 1.5)
	var already := _dummy(c, 5.0)
	c.step()
	eq(c.use_artifact(), false, "chi è entro 1,5 m si colpisce già")
	_kill(c, already)
	var far := _dummy(c, 6.9)
	eq(c.use_artifact(), true)
	near(c.attacks.beyond_light_m(), 3.0)
	ok(c.attacks.can_hit(far))
	far.r = 7.1
	eq(c.attacks.can_hit(far), false)


## Il Soffio accorcia la luce: il Razzo parte da dove finisce adesso.
func test_razzo_follows_a_shorter_light() -> void:
	var c := _with(&"razzo", &"veggente", &"larga")
	var e := _dummy(c, 7.5)
	c.light = 6.0
	c.state.light_mode = &"media"
	eq(c.use_artifact(), true)
	c.step()
	ok(c.attacks.can_hit(e))
	var moths := range(4).map(func(i: int) -> Enemy: return _walker(c, 5.0, &"falena"))
	_advance(c, 2.0 * TICK)
	ok(c.light < 6.0, "le Falene la accorciano")
	eq(c.attacks.can_hit(e), c.light + 1.5 >= e.r)
	eq(moths.size(), 4)


func test_cassa_slows_who_is_lit() -> void:
	var c := _with(&"cassa_di_sale", &"veggente", &"media")
	c.attackers_enabled = false
	var lit := _walker(c, 5.5)
	var dark := _walker(c, 9.0)
	eq(c.use_artifact(), true)
	c.step()
	near(lit.slow, 0.4)
	near(dark.slow, 0.0)
	_advance(c, 4.95)
	near(lit.slow, 0.4)
	_advance(c, TICK)
	near(lit.slow, 0.0, 0.001, "dopo 5 s finisce")


## Insieme a Sale e Ultimo metro non supera il 60%.
func test_cassa_respects_the_limit() -> void:
	var c := _with(&"cassa_di_sale", &"guardiano", &"stretta", [&"ultimo_metro"])
	c.attackers_enabled = false
	c.state.upgrades[&"sale"] = 3
	var e := _walker(c, 3.9)
	eq(c.use_artifact(), true)
	c.step()
	near(e.slow, 0.6)
	c = _with(&"cassa_di_sale", &"becchino", &"stretta", [&"ultimo_metro"])
	c.state.upgrades[&"sale"] = 5
	_walker(c, 3.9)
	c.light = 4.0
	eq(c.use_artifact(), false, "è già al limite")


## Fermo contro il faro la lentezza non conta, a meno che dia danno con Fossa luminosa.
func test_cassa_on_someone_standing() -> void:
	for card: String in ["", "fossa_luminosa"]:
		var c := _with(&"cassa_di_sale", &"becchino", &"media", [] if card.is_empty() else [StringName(card)])
		_walker(c, 0.5)
		eq(c.use_artifact(), not card.is_empty(), card)


## Ogni fascia accesa dà il danno e la barra di quella di chi combatte.
func test_lanterna_rossa() -> void:
	# Le Visioni salgono mentre si misura.
	Db.override("personaggi.veggente.crescita.bonus_danno", 0.0)
	for hero in HEROES:
		for mode in Db.LIGHT_MODES:
			var c := _with(&"lanterna_rossa", hero, mode)
			for band in Bands.lit_in(mode):
				if band == Db.character(hero).fascia:
					continue
				var e := _dummy(c, 5.5 if mode == &"media" and band == &"bordo" else PLACES[band])
				var plain: float = _hits(c)[0].amount
				c.artifact_used = false
				eq(c.use_artifact(), true, "%s %s %s" % [hero, mode, band])
				_advance(c, 1.0)
				c.attacks._set_focus(null)
				c.attacks._kept_bonus = 0.0
				c.attacks._attack_t = 0.0
				near(_hits(c)[0].amount / plain, 1.0 + 0.3 * Bands.strength(mode), 0.001, "%s %s %s" % [hero, mode, band])
				if hero != &"veggente":
					c.state.growth[hero] = 0.0
					_kill(c, e)
					ok(c.state.growth[hero] > 0.0, "%s %s %s: barra" % [hero, mode, band])
				else:
					ok(c.state.growth[hero] > 0.0, "Visioni %s %s" % [mode, band])
					c.state.growth[hero] = 0.0
					_kill(c, e)
					near(c.state.growth[hero], Abilities.visioni_per_death(c.state), 0.0001, "Visioni %s %s: morte" % [mode, band])
				c.artifact_ticks = 0
				c.state.growth[hero] = 0.0
				c.attacks._attack_t = 0.0
	Db.reset()


## Al buio non c'è fascia da accendere, e chi è già nella fascia giusta non ne ha bisogno.
func test_lanterna_rossa_changes_only_other_bands() -> void:
	var c := _with(&"lanterna_rossa", &"becchino", &"stretta")
	_dummy(c, 2.0)
	_dummy(c, 6.0)
	eq(c.use_artifact(), false)
	c = _with(&"lanterna_rossa", &"guardiano", &"larga")
	var inside := _dummy(c, 5.0)
	var edge := _dummy(c, 7.5)
	eq(c.use_artifact(), true)
	eq(_hits(c)[0].uid, edge.uid, "chi colpire si sceglie come sempre: prima il Bordo")
	eq(c.attacks._fills_bar(inside), true)


func test_catrame() -> void:
	var c := _with(&"catrame", &"becchino")
	c.state.hp = c.state.max_hp()
	eq(c.use_artifact(), false, "il faro è intero")
	eq(c.artifact_used, false)
	c.state.hp -= 5.0
	eq(c.use_artifact(), true)
	near(c.state.hp, 70.0, 0.001, "mai oltre il massimo")
	c = _with(&"catrame", &"becchino", &"larga", [&"olio_nero"])
	c.state.hp = 30.0
	eq(c.use_artifact(), true)
	near(c.state.hp, 50.0)


## Mani e Risacca agiscono di nuovo, subito su chi è nella loro fascia.
func test_conchiglia_repeats_the_passives() -> void:
	var c := _with(&"conchiglia", &"veggente", &"larga")
	var edge := _dummy(c, 7.0)
	var heart := _dummy(c, 3.0)
	var middle := _dummy(c, 5.0, PI)
	c.step()
	eq(_events(c, &"wave") + _events(c, &"hands"), [], "le hanno già avute")
	eq(c.use_artifact(), true)
	c.step()
	eq(_events(c, &"wave").map(_uid), [edge.uid])
	eq(_events(c, &"hands").map(_uid), [heart.uid])
	near(heart.stun_t, 1.0 - TICK)
	eq(_events(c, &"mark"), [])
	# Chi era alla luce ma fuori dalle loro fasce le avrà quando ci arriva.
	middle.r = 3.5
	c.events.clear()
	c.step()
	eq(_events(c, &"hands").map(_uid), [middle.uid])
	_advance(c, 3.0)
	eq(_events(c, &"hands").size(), 1, "una volta sola")


## Anche la seconda Risacca porta con sé chi è vicino: chi è alla luce di nuovo, chi è al buio solo se non lo è
## mai stato.
func test_conchiglia_shares_the_wave() -> void:
	var c := _with(&"conchiglia", &"veggente", &"larga")
	var edge := _dummy(c, 6.8)
	var middle := _dummy(c, 5.0)
	_dummy(c, 3.9)
	_dummy(c, 9.0)
	var fresh := _dummy(c, 9.0, 0.0, false)
	eq(c.use_artifact(), true)
	c.step()
	eq(_events(c, &"wave").map(_uid), [edge.uid, middle.uid, fresh.uid])
	_advance(c, 3.0)
	eq(_events(c, &"wave").size(), 3, "una volta sola")


func test_conchiglia_with_voci_nella_nebbia_and_the_limits() -> void:
	var c := _with(&"conchiglia", &"veggente", &"media", [&"voci_nella_nebbia"])
	var edge := _dummy(c, 5.0)
	var boss := _boss(c, 3.0)
	c.step()
	c.use_artifact()
	c.step()
	near(_events(c, &"wave")[0].push_m, 3.0, 0.001, "1,5 × 2 × 1,5, entro il limite")
	near(_events(c, &"hands")[0].duration_s, 0.5 * 2.0 * 1.5)
	eq([edge.uid, boss.uid], [_events(c, &"wave")[0].uid, _events(c, &"hands")[0].uid])


## Senza passive accese, con il solo Marchio, o su chi deve ancora averle, non c'è nulla da ripetere.
func test_conchiglia_without_effect() -> void:
	var c := _with(&"conchiglia", &"becchino", &"stretta")
	_dummy(c, 3.0)
	c.step()
	eq(c.use_artifact(), false, "Stretta: nessuna passiva")
	c = _with(&"conchiglia", &"becchino", &"larga")
	_dummy(c, 5.0)
	c.step()
	eq(c.use_artifact(), false, "nel Centro c'è solo il Marchio, che resta")
	_dummy(c, 9.0)
	c.step()
	eq(c.use_artifact(), false, "al buio nessuna passiva")
	_dummy(c, 7.0)
	eq(c.use_artifact(), true)


## Senza effetto non si consuma, e non resta traccia.
func test_without_effect_it_stays_ready() -> void:
	for id in Db.ids(&"artefatti"):
		var c := _with(id, &"veggente")
		c.state.hp = c.state.max_hp()
		eq(c.use_artifact(), false, id)
		_dummy(c, 13.0)
		c.step()
		eq(c.use_artifact(), false, id)
		eq([c.artifact_used, c.artifact_ticks, _events(c, &"artifact")], [false, 0, []], id)
	var none := _with(&"", &"veggente")
	none.state.hp = 1.0
	_dummy(none, 3.0)
	eq(none.use_artifact(), false)
	none.step()
	eq(_events(none, &"artifact"), [])


func test_once_per_round() -> void:
	for id in Db.ids(&"artefatti"):
		var c := _useful(id)
		eq(c.use_artifact(), true, id)
		eq(c.use_artifact(), false, id)
		c.state.hp = 1.0
		_advance(c, 8.0)
		_crowd(c)
		_advance(c, 1.0)
		eq(_events(c, &"artifact").size(), 1, "%s: nemmeno da solo" % id)
		var next := Combat.new(c.state, {groups = [], bosses = []})
		_crowd(next)
		next.state.hp = 60.0
		next.step()
		eq(next.use_artifact(), true, "%s: pronto al round dopo" % id)


## Sotto il 30% della salute massima scatta da solo, una volta. Chi l'ha già usato non ne ha un altro.
func test_automatic_use() -> void:
	for id in Db.ids(&"artefatti"):
		var c := _useful(id)
		c.state.hp = 21.0
		_advance(c, 0.5)
		eq(_events(c, &"artifact"), [], "%s: 21 su 70 è il 30%%" % id)
		_crowd(c)
		c.state.hp = 20.9
		c.step()
		eq(_events(c, &"artifact"), [{type = &"artifact", uid = 0, id = id, alone = true}])
		eq(c.artifact_used, true)
		_advance(c, 8.0)
		_crowd(c)
		c.state.hp = 5.0
		_advance(c, 1.0)
		eq(_events(c, &"artifact").size(), 1, id)


## Cominciato il round già in pericolo, aspetta il momento in cui serve.
func test_automatic_use_waits_until_it_works() -> void:
	var c := _with(&"campana", &"veggente")
	c.attackers_enabled = false
	c.state.hp = 10.0
	var e := _dummy(c, 5.0)
	_advance(c, 1.0)
	eq(c.artifact_used, false)
	e.r = 3.9
	c.step()
	eq(c.artifact_used, true)


## Con Vetro incrinato la salute massima è più bassa, e la soglia con lei.
func test_automatic_use_follows_the_highest_health() -> void:
	var c := _with(&"catrame", &"veggente", &"larga", [&"vetro_incrinato"])
	_dummy(c, 3.0)
	c.state.hp = 15.0
	c.step()
	eq(c.artifact_used, false, "15 su 49")
	c.state.hp = 14.0
	c.step()
	near(c.state.hp, 34.0)


## Se il faro cade nello stesso passo è finita.
func test_no_rescue_after_the_end() -> void:
	var c := _with(&"catrame", &"veggente")
	c.attackers_enabled = false
	c.state.hp = 25.0
	var e := _walker(c, 0.5)
	e.data = e.data.merged({danno = 40}, true)
	_advance(c, 3.0)
	eq([c.finished, c.won, c.state.hp], [true, false, 0.0])
	eq(c.artifact_used, false)


func _with(id: StringName, hero: StringName, mode := &"larga", cards: Array = []) -> Combat:
	var c := _combat(hero, mode, cards)
	c.state.artifact = id
	return c


## Un combattimento in cui ogni artefatto serve a qualcosa.
func _useful(id: StringName) -> Combat:
	var c := _with(id, &"veggente", &"media")
	_crowd(c)
	c.step()
	c.state.hp = 60.0
	return c


## Uno nel Cuore, uno sul Bordo che cammina piano e uno appena al buio.
func _crowd(c: Combat) -> void:
	_dummy(c, 3.0)
	_dummy(c, 5.0).data = Db.enemy(&"naufrago").merged({velocita = 0.01, danno = 0}, true)
	_dummy(c, 7.5)


func _boss(c: Combat, r: float) -> Enemy:
	var e := c.spawn(&"palombaro", 0.0, r)
	e.data = e.data.merged({velocita = 0.0, danno = 0}, true)
	e.max_hp = HUGE_HP
	e.hp = HUGE_HP
	e.bands_entered.assign(Bands.ALL)
	e.was_pushed = true
	return e


func _uid(event: Dictionary) -> int:
	return event.uid
