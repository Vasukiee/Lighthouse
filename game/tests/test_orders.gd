extends TestCase
## Gli ordini dati con un tocco: spec sezione 5. Che senza ordini non cambi nulla lo dice test_no_orders.

const TICK := Combat.TICK
const HUGE_HP := 1e6
const HEROES: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]


## Un tocco comanda una Fossa sola: chiesta mentre si ricarica, la prossima aspetta il giocatore, e quelle dopo
## tornano a scattare da sole.
func test_a_tap_commands_one_fossa() -> void:
	var c := _fighting(&"becchino")
	_dummy(c, 4.0)
	_step(c, 1)
	eq(_fosse(c).size(), 1, "da sola")
	eq(c.give_order(_fossa()), true)
	_step(c, 1)
	eq(_fosse(c).size(), 0, "non è pronta: il tocco non la fa scattare")
	eq(_refusals(c), [&"recharge"])
	_step(c, 600)
	eq(_fosse(c).size(), 0, "pronta da tempo, aspetta")
	eq([c.combat.attacks.fossa_ready(), c.has_order()], [true, true])
	eq(c.give_order(_fossa()), true)
	_step(c, 1)
	eq(_fosse(c).size(), 1, "al passo dopo")
	eq(_refusals(c), [])
	eq([c.has_order(), c.state.standing_order], [false, {}], "torna automatica")
	_step(c, 239)
	eq(_fosse(c).size(), 0, "dopo 12 s, non prima")
	_step(c, 1)
	eq(_fosse(c).size(), 1, "da sola")
	_step(c, 240)
	eq(_fosse(c).size(), 1, "e anche quella dopo")


## Pronta e con qualcuno alla luce, si apre dove si tocca senza passare in mano.
func test_a_tap_on_a_ready_fossa_leaves_it_automatic() -> void:
	var c := _fighting(&"becchino")
	Db.override("personaggi.becchino.abilita.nemici", 1)
	_dummy(c, 3.0)
	var far := _dummy(c, 5.0, PI)
	eq(c.give_order(_fossa(Vector2(-5.0, 0.0))), true)
	_step(c, 1)
	eq(_fosse(c).map(func(e: Dictionary) -> Array: return e.uids), [[far.uid]])
	eq(c.has_order(), false)
	_step(c, 240)
	eq(_fosse(c).size(), 1, "la successiva da sola")
	Db.reset()


## Il pulsante blocca chi è vicino al faro, un tocco sul campo chi è vicino al punto. Numero e durata sono i soliti.
func test_fossa_chooses_whom() -> void:
	for case: Array in [
		[Vector2.ZERO, [0, 1, 2]], [Vector2(-5.0, 0.0), [4, 3, 0]], [Vector2(0.0, 40.0), [2, 1, 0]],
	]:
		var c := _fighting(&"becchino")
		c.combat.attacks._fossa_t = 1.0
		c.combat.attacks._attack_t = 1e6
		var all := [_dummy(c, 2.0), _dummy(c, 3.0, 0.2), _dummy(c, 4.0, 0.8), _dummy(c, 4.5, PI),
				_dummy(c, 5.0, PI), _dummy(c, 9.0, PI)]
		eq(c.give_order(_fossa()), true)
		_step(c, 40)
		eq(_fosse(c).size(), 0)
		eq(c.give_order(_fossa(case[0])), true)
		_step(c, 1)
		var trapped: Array = _fosse(c)[0].uids
		eq(trapped, case[1].map(func(i: int) -> int: return all[i].uid), str(case[0]))
		for i: int in case[1]:
			near(all[i].stun_t, 3.0)


func test_fossa_without_anyone_lit_is_not_wasted() -> void:
	var c := _fighting(&"becchino")
	var dark := _dummy(c, 9.0)
	c.give_order(_fossa(Vector2(9.0, 0.0)))
	_step(c, 1)
	eq(_fosse(c).size(), 0)
	eq(_refusals(c), [&"nobody"])
	eq(dark.stun_t, 0.0)
	eq(c.combat.attacks.fossa_ready(), true, "resta pronta")
	_step(c, 1)
	eq(_refusals(c), [], "il tocco è finito lì")
	var lit := _dummy(c, 4.0)
	_step(c, 40)
	eq(lit.stun_t, 0.0, "non scatta in ritardo")
	c.give_order(_fossa())
	_step(c, 1)
	eq(_fosse(c)[0].uids, [lit.uid])
	eq(c.has_order(), false, "aperta quella, torna automatica")


func test_auto_gives_the_fossa_back() -> void:
	var c := _fighting(&"becchino")
	eq(c.give_order({kind = &"auto"}), false, "non c'è nulla da restituire")
	_dummy(c, 4.0)
	_step(c, 1)
	eq(_fosse(c).size(), 1)
	c.give_order(_fossa())
	_step(c, 300)
	eq(_fosse(c).size(), 0)
	eq(c.state.standing_order, {kind = &"fossa"})
	eq(c.give_order({kind = &"auto"}), true)
	eq(c.state.standing_order, {})
	_step(c, 1)
	eq(_fosse(c).size(), 1)


## Più tocchi nello stesso passo valgono come l'ultimo.
func test_last_fossa_tap_wins() -> void:
	var c := _fighting(&"becchino")
	Db.override("personaggi.becchino.abilita.nemici", 1)
	_dummy(c, 3.0)
	var far := _dummy(c, 5.0, PI)
	c.combat.attacks._fossa_t = 1.0
	c.give_order(_fossa())
	_step(c, 40)
	c.give_order(_fossa())
	c.give_order(_fossa(Vector2(-5.0, 0.0)))
	_step(c, 1)
	eq(_fosse(c).map(func(e: Dictionary) -> Array: return e.uids), [[far.uid]])
	Db.reset()


func test_fossa_charge() -> void:
	var c := _fighting(&"becchino")
	_dummy(c, 4.0)
	near(c.combat.attacks.fossa_charge(), 1.0)
	_step(c, 1)
	near(c.combat.attacks.fossa_charge(), 0.0)
	_step(c, 120)
	near(c.combat.attacks.fossa_charge(), 0.5)
	c.state.growth[&"becchino"] = 1.0
	near(c.combat.attacks.fossa_charge(), 0.5, 0.001, "le Anime contano dalla prossima")


## Fissa chi si tocca finché muore o esce dalla luce, poi sceglie da sola.
func test_target_is_held() -> void:
	for way: String in ["muore", "esce"]:
		var c := _fighting(&"veggente")
		var strong := _dummy(c, 4.0)
		var weak := _dummy(c, 5.0, PI)
		weak.hp = 1000.0
		_step(c, 40)
		var attacks := c.combat.attacks
		ok(attacks.focus_stacks >= 3)
		eq(c.give_order({kind = &"target", uid = weak.uid}), true)
		ok(attacks.focus_stacks >= 3, "la serie si azzera al colpo, non al tocco")
		eq(attacks.ordered_target(), weak)
		c.combat.events.clear()
		_step(c, 40)
		var hits := _hits(c)
		ok(hits.size() >= 3)
		ok(hits.all(func(e: Dictionary) -> bool: return e.uid == weak.uid), way)
		eq(attacks.focus_stacks, hits.size(), "colpi di seguito da capo")
		eq(strong.hits_in_row, 0)
		if way == "muore":
			c.combat.damage(weak, 1e9, &"veggente")
		else:
			weak.r = 9.0
			weak.prev_r = 9.0
		c.combat.events.clear()
		_step(c, 40)
		eq(attacks.ordered_target(), null, way)
		ok(_hits(c).all(func(e: Dictionary) -> bool: return e.uid == strong.uid), way)
		if way == "esce":
			weak.r = 5.0
			c.combat.events.clear()
			_step(c, 40)
			ok(_hits(c).all(func(e: Dictionary) -> bool: return e.uid == strong.uid), "l'ordine non torna")


## Due tocchi in fretta prima del colpo non dimezzano due volte ciò che Memoria conserva.
func test_quick_changes_of_target_cost_nothing() -> void:
	var kept := []
	for taps: int in [1, 5]:
		var c := _fighting(&"veggente")
		c.state.char_card = &"terzo_occhio"
		_dummy(c, 4.0)
		var others := [_dummy(c, 5.0, PI), _dummy(c, 5.0, 1.0)]
		others.map(func(e: Enemy) -> void: e.hp = 1000.0)
		_step(c, 60)
		for i in taps:
			c.give_order({kind = &"target", uid = others[i % 2].uid})
		_step(c, 20)
		kept.append(c.combat.attacks.focus_bonus())
	eq(kept[0], kept[1])
	ok(kept[0] > 0.1)


func test_target_must_be_in_the_light() -> void:
	var c := _fighting(&"veggente")
	var dark := _dummy(c, 7.0)
	_step(c, 1)
	eq(c.give_order({kind = &"target", uid = dark.uid}), false, "al buio non si bersaglia")
	var dead := _dummy(c, 4.0)
	_step(c, 1)
	c.combat.damage(dead, 1e9, &"veggente")
	eq(c.give_order({kind = &"target", uid = dead.uid}), false, "già morto")
	c.state.cards.append(&"occhio_nel_buio")
	eq(c.give_order({kind = &"target", uid = dark.uid}), true, "con Occhio nel buio, a 1 m dalla luce")
	c.combat.events.clear()
	_step(c, 20)
	ok(_hits(c).size() > 0 and _hits(c).all(func(e: Dictionary) -> bool: return e.uid == dark.uid))
	var farther := _dummy(c, 7.6)
	_step(c, 1)
	eq(c.give_order({kind = &"target", uid = farther.uid}), false, "oltre la sua distanza no")


func test_auto_forgets_the_target() -> void:
	var c := _fighting(&"veggente")
	var strong := _dummy(c, 4.0)
	var weak := _dummy(c, 5.0, PI)
	weak.hp = 1000.0
	_step(c, 1)
	c.give_order({kind = &"target", uid = weak.uid})
	eq(c.has_order(), true)
	eq(c.give_order({kind = &"auto"}), true)
	eq([c.has_order(), c.combat.attacks.ordered_target()], [false, null])
	c.combat.events.clear()
	_step(c, 40)
	ok(_hits(c).all(func(e: Dictionary) -> bool: return e.uid == strong.uid), "prima di colpirlo non cambia nulla")


## Il raggio colpisce chi sta sulla linea scelta; se non c'è nessuno fa da solo, e poi si ricorda.
func test_direction_is_held() -> void:
	var c := _fighting(&"guardiano")
	# Sul Bordo anche lui: da solo il Guardiano sceglierebbe il più vicino tra quelli.
	var nearest := _dummy(c, 4.5)
	var chosen := _dummy(c, 5.0, 2.0)
	var behind := _dummy(c, 5.5, 2.02)
	eq(c.give_order({kind = &"direction", angle = 2.0}), true)
	_step(c, 1)
	eq(_uids(c), [chosen.uid, behind.uid])
	for e: Enemy in [chosen, behind]:
		e.r = 9.0
	c.combat.events.clear()
	_step(c, 25)
	eq(_uids(c), [nearest.uid], "sulla linea non c'è nessuno alla luce")
	eq(c.state.standing_order, {kind = &"direction", angle = 2.0})
	chosen.r = 5.0
	c.combat.events.clear()
	_step(c, 20)
	eq(_uids(c), [chosen.uid], "la direzione resta")
	c.give_order({kind = &"auto"})
	c.combat.events.clear()
	_step(c, 20)
	eq(_uids(c), [nearest.uid])


func test_direction_with_occhio_nel_buio() -> void:
	var c := _fighting(&"guardiano")
	_dummy(c, 3.0)
	var dark := _dummy(c, 7.0, 2.0)
	c.give_order({kind = &"direction", angle = 2.0 - TAU})
	c.state.cards.append(&"occhio_nel_buio")
	_step(c, 1)
	eq(_uids(c), [dark.uid])


func test_refused_orders() -> void:
	var good := {
		&"becchino": _fossa(Vector2(1.0, 2.0)), &"veggente": {kind = &"target", uid = 1},
		&"guardiano": {kind = &"direction", angle = 1.0},
	}
	for hero in HEROES:
		var c := _fighting(hero)
		_dummy(c, 4.0)
		_step(c, 1)
		for other in HEROES:
			if other != hero:
				eq(c.give_order(good[other]), false, "%s: %s" % [hero, good[other]])
		for bad: Dictionary in _malformed():
			eq(c.give_order(bad), false, "%s: %s" % [hero, bad])
		eq([c.has_order(), c.state.standing_order], [false, {}])
		eq(c.give_order(good[hero]), true, hero)
		c.combat.finished = true
		eq(c.give_order(good[hero]), false, "a combattimento finito")
		eq(c.give_order({kind = &"auto"}), false)
	var prep := _in_prep(&"becchino")
	eq(prep.give_order(good[&"becchino"]), false, "in preparazione")
	eq(RunController.new().give_order(good[&"becchino"]), false, "senza partita")


## Ogni round comincia in automatico, qualunque ordine ci fosse alla fine di quello prima.
func test_every_round_starts_by_itself() -> void:
	var orders := {
		&"becchino": _fossa(), &"veggente": {kind = &"target", uid = 1}, &"guardiano": {kind = &"direction", angle = 1.0},
	}
	for hero in HEROES:
		var c := _fighting(hero, null, 4)
		_dummy(c, 4.0)
		_step(c, 1)
		c.give_order(orders[hero])
		_step(c, 40)
		if hero != &"veggente":
			eq(c.has_order(), true, "%s: fino alla fine del round" % hero)
		_win(c)
		eq(c.state.round, 5)
		c.ignite()
		eq([c.has_order(), c.state.standing_order], [false, {}], hero)
		if hero == &"becchino":
			_dummy(c, 4.0)
			_step(c, 1)
			eq(_fosse(c).size(), 1, "scatta da sola")
		_step(c, 1)
		c.give_order(orders[hero])
		_win(c)
		eq([c.state.round, c.state.phase], [6, &"card"])
		eq(c.state.standing_order, {}, "anche con un eroe nuovo")
		c.start(9)
		eq(c.state.standing_order, {})


## Ripreso a metà, ogni ordine è com'era: la Fossa in mano, quella appena aperta con un tocco, il raggio puntato, Auto.
func test_resume_in_every_state() -> void:
	# Eroe, ordini dati con il loro passo, se alla fine comanda il giocatore.
	for case: Array in [
		[&"becchino", {20: _fossa()}, true],
		[&"becchino", {20: _fossa(), 500: _fossa(Vector2(2.0, 1.0))}, false],
		[&"becchino", {20: _fossa(), 60: {kind = &"auto"}}, false],
		[&"guardiano", {20: {kind = &"direction", angle = 2.0}}, true],
		[&"guardiano", {20: {kind = &"direction", angle = 2.0}, 60: {kind = &"auto"}}, false],
	]:
		var store := SaveStore.new(temp_dir())
		var c := _fighting(case[0], store, 4)
		for i in 560:
			if i in case[1]:
				eq(c.give_order(case[1][i]), true, str(case))
			_step(c, 1)
		eq([c.combat.finished, c.has_order()], [false, case[2]], str(case))
		c.save_fight()
		var other := _resumed(store)
		eq(_differences(_picture(other), _picture(c)), [], str(case))
		for game: RunController in [c, other]:
			while not game.combat.finished:
				_step(game, 1)
			game.finish_combat()
		eq(other.state.to_dict(), c.state.to_dict(), "%s: fine del round" % str(case))


## L'amo manuale resta manuale: nella partita ripresa a metà combattimento, al round dopo e in preparazione. Rimesso
## automatico, lo resta anche lui.
func test_manual_hook_survives() -> void:
	var store := SaveStore.new(temp_dir())
	# Il Pescatore c'è solo a campagna finita.
	var profile := store.profile()
	for night in range(1, Nights.total() + 1):
		profile.campagna.vinte[Campaign.NORMAL][night] = false
	store.save_profile(profile)
	var c := _fighting(&"pescatore", store)
	eq(c.state.hook_by_hand, false, "si comincia in automatico")
	_step(c, 20)
	eq(c.give_order({kind = &"amo", uid = 0}), true)
	_step(c, 100)
	c.save_fight()
	var other := _resumed(store)
	eq([other.has_order(), other.state.hook_by_hand, other._at_ignite.hook_by_hand], [true, true, false], "ripresa a metà")
	eq(_differences(_picture(other), _picture(c)), [])
	_win(other)
	eq([other.state.phase, other.state.round, other.state.hook_by_hand], [&"prep", 2, true])
	other = _resumed(store)
	eq(other.state.hook_by_hand, true, "ripresa in preparazione")
	eq(other.ignite(), true)
	eq(other.has_order(), true, "al round dopo")
	eq(other.combat.attacks.is_hook_by_hand(), true)
	eq(other.give_order({kind = &"auto"}), true)
	_win(other)
	other = _resumed(store)
	other.ignite()
	eq(other.has_order(), false)
	# Le partite salvate prima non sanno dell'interruttore.
	var old := other.state.to_dict()
	old.erase(&"hook_by_hand")
	RunState.fill_later(old)
	eq(RunState.from_dict(old).hook_by_hand, false)


## Salvate davvero dalla 0.5.1, dove Fossa in mano e direzione passavano al round dopo. In preparazione il round comincia
## in automatico; a metà si rifà con l'ordine che c'era ad "Accendi", e i valori possono cambiare un poco.
func test_runs_of_the_0_5_1() -> void:
	# Le ondate con cui la partita è stata salvata: con quelle di adesso ripartirebbe da "Accendi".
	Db.override("regole.nemici.crescita_salute.libera", 0.105)
	Db.override("regole.mare.per_punto", 0.0)
	Db.override("regole.composizione.per_round.libera", 1.4)
	Db.override("personaggi.veggente.danno", 19)
	Db.override("carte.voci_nella_nebbia.meno_danno", 0.15)
	# File → il round e il passo raggiunto.
	var saves := {"fossa": [2, 640], "raggio": [8, 300]}
	for name: String in saves:
		var store := SaveStore.new(temp_dir())
		_put_0_5_1("%s_preparazione" % name)
		var before := store.load_run()
		eq(before.standing_order.is_empty(), false, name)
		var c := _resumed(store)
		eq([c.state.phase, c.state.round, c.state.oil], [&"prep", saves[name][0], before.oil], name)
		eq(c.ignite(), true, name)
		eq([c.has_order(), store.load_run().standing_order], [false, {}], name)
		_finish(c)
		ok(c.state.phase != &"lost", name)
		_put_0_5_1("%s_combattimento" % name)
		before = store.load_run()
		eq(before.standing_order.is_empty(), false, name)
		c = _resumed(store)
		eq([c.state.round, c.combat.tick, c.combat.finished], saves[name] + [false], name)
		eq(c._at_ignite.standing_order, before.standing_order, name)
		eq(c._actions, Array(before.fight.purchases, TYPE_DICTIONARY, &"", null), name)
		eq(c.has_order(), name == "raggio", "%s: il raggio resta fino alla fine del round, la Fossa si è già aperta" % name)
		_step(c, 1)
		c.save_fight()
		eq(_differences(_picture(_resumed(store)), _picture(c)), [], "%s: da qui in poi torna uguale" % name)
		_finish(c)
		ok(c.state.phase != &"lost", name)
		eq(c.state.round, saves[name][0] + 1, name)
	Db.reset()


## Ordini e acquisti mescolati, con chiusura brusca, pausa e seconda ripresa: stesso stato e stesso seguito.
func test_resume_is_exact() -> void:
	for hero in HEROES:
		var store := SaveStore.new(temp_dir())
		var c := _fighting(hero, store, 4)
		# Un ordine ogni 60 passi, o appena c'è qualcuno da bersagliare: la Risacca li tiene spesso al buio.
		var given := 0
		var next := 20
		for i in 700:
			_step(c, 1)
			if c.combat.finished:
				break
			if i >= next and _order_something(c, 20 + 60 * given):
				given += 1
				next = i + 60
			if i in [100, 300]:
				eq(c.buy(&"mura", c.state.upgrades[&"mura"]), true)
				eq(_differences(_picture(_resumed(store)), _picture(c)), [], "%s %d: dopo l'acquisto" % [hero, i])
			if i % 150 == 149:
				c.save_fight()
				eq(_differences(_picture(_resumed(store)), _picture(c)), [], "%s %d: dopo la pausa" % [hero, i])
		var kinds := {}
		for action: Dictionary in store.load_run().fight.purchases:
			kinds[action.get("kind", &"acquisto")] = true
		eq(kinds.size(), 3, "%s: %s" % [hero, kinds.keys()])
		c.save_fight()
		if c.combat.finished:
			continue
		var other := _resumed(store)
		for game: RunController in [c, other]:
			while not game.combat.finished:
				_step(game, 1)
			eq(game.finish_combat(), true)
		eq(other.state.to_dict(), c.state.to_dict(), "%s: fine del round" % hero)


## Un ordine non si scrive subito: arriva sul disco con la prossima pausa o il prossimo acquisto.
func test_orders_do_not_write_at_once() -> void:
	var store := SaveStore.new(temp_dir())
	var c := _fighting(&"becchino", store)
	var changes := [0]
	c.changed.connect(func() -> void: changes[0] += 1)
	_step(c, 10)
	c.give_order(_fossa(Vector2(1.5, -2.0)))
	eq(store.load_run().fight, {tick = 0, purchases = []})
	eq(changes[0], 0)
	c.state.oil = 100
	c.save_fight()
	eq(store.load_run().fight, {tick = 10, purchases = [{tick = 10, kind = &"fossa", x = 1.5, y = -2.0}]})


## Rifare un combattimento con ordini, lasciato a metà o abbandonato, conta le creature una volta sola.
func test_bestiary_counts_once() -> void:
	for hero in HEROES:
		var expected := {}
		for way: String in ["mai interrotto", "ripreso", "abbandonato da disco"]:
			var store := SaveStore.new(temp_dir())
			store.save_profile({})
			var c := _fighting(hero, store, 4)
			for i in 400:
				_step(c, 1)
				if i % 60 == 20:
					_order_something(c, i)
			c.save_fight()
			if way == "ripreso":
				c = _resumed(store)
				c.save_fight()
				c = _resumed(store)
			elif way == "abbandonato da disco":
				c = RunController.new(store)
			c.start(9)
			var counted: Dictionary = store.profile().bestiary
			if expected.is_empty():
				expected = counted
				ok(expected.values().any(func(e: Dictionary) -> bool: return e.kills > 0), hero)
			eq(counted, expected, "%s %s" % [hero, way])


func test_impossible_saves() -> void:
	var rejected: Array = _malformed().map(func(order: Dictionary) -> Array: return [&"becchino", order])
	rejected += [
		[&"becchino", {kind = &"target", uid = 1}], [&"veggente", _fossa()],
		[&"guardiano", _fossa()], [&"becchino", {kind = &"direction", angle = 1.0}],
		[&"becchino", _fossa().merged({id = &"mura"})],
	]
	var store := SaveStore.new(temp_dir())
	for case: Array in rejected:
		var c := _fighting(case[0], store)
		var data := store.load_run()
		data.fight = {tick = 90, purchases = [case[1].merged({tick = 60})]}
		store.save_run(data)
		eq(store.load_run(), {}, str(case))
		ok(not store.last_error.is_empty(), str(case))
		eq(c.state.standing_order, {})
	# Un nemico non ancora comparso: con altri valori compariva prima. Il round riparte da "Accendi".
	_fighting(&"veggente", store)
	var early := store.load_run()
	early.fight = {tick = 90, purchases = [{tick = 60, kind = &"target", uid = 1000}]}
	store.save_run(early)
	eq(_resumed(store).combat.tick, 0)
	# Un nemico che c'è stato ma non si può più colpire non rovina la partita: l'ordine non fa nulla.
	_fighting(&"veggente", store)
	var late := store.load_run()
	late.fight = {tick = 90, purchases = [{tick = 60, kind = &"target", uid = 1}]}
	store.save_run(late)
	eq(_resumed(store).has_order(), false)


func test_impossible_standing_orders() -> void:
	var store := SaveStore.new(temp_dir())
	for case: Array in [
		[&"becchino", {kind = &"direction", angle = 1.0}], [&"guardiano", {kind = &"fossa"}],
		[&"veggente", {kind = &"target", uid = 1}], [&"guardiano", {kind = &"direction"}],
		[&"guardiano", {kind = &"direction", angle = NAN}], [&"guardiano", {kind = &"direction", angle = 1}],
		[&"becchino", {kind = &"fossa", x = 1.0}], [&"becchino", {kind = "fossa"}], [&"becchino", {kind = &"auto"}],
		[&"becchino", {altro = 1}], [&"becchino", 4], [&"becchino", null],
	]:
		_in_prep(case[0], store)
		var data := store.load_run()
		data.standing_order = case[1]
		store.save_run(data)
		eq(store.load_run(), {}, str(case))
	for case: Array in [[&"becchino", {kind = &"fossa"}], [&"guardiano", {kind = &"direction", angle = -2.5}]]:
		for phase: StringName in [&"prep", &"card"]:
			_in_prep(case[0], store)
			var data := store.load_run()
			data.standing_order = case[1]
			data.phase = phase
			data.offered.assign([&"debito"])
			store.save_run(data)
			eq(store.load_run().is_empty(), phase == &"card", "%s in %s" % [case, phase])


func _malformed() -> Array[Dictionary]:
	return [
		{}, {kind = &"altro"}, {kind = "fossa", x = 0.0, y = 0.0}, {kind = 3},
		{kind = &"fossa"}, {kind = &"fossa", x = NAN, y = 0.0}, {kind = &"fossa", x = 0.0, y = INF},
		{kind = &"fossa", x = 0, y = 0}, {kind = &"fossa", x = 0.0, y = 0.0, z = 0.0},
		{kind = &"target"}, {kind = &"target", uid = 1.0}, {kind = &"target", uid = -1},
		{kind = &"direction"}, {kind = &"direction", angle = NAN}, {kind = &"direction", angle = -INF},
		{kind = &"direction", angle = "1"}, {kind = &"auto", uid = 1},
	]


## Un ordine adatto a chi combatte, ogni tanto Auto. Dipende solo da ciò che c'è in campo. Falso se non c'è
## nessuno da bersagliare.
func _order_something(c: RunController, i: int) -> bool:
	match c.state.active():
		&"becchino":
			eq(c.give_order(_fossa(Vector2(i % 5 - 2.0, 1.5))), true)
		&"guardiano":
			eq(c.give_order({kind = &"direction", angle = i * 0.7}), true)
		&"veggente":
			var lit := c.combat.enemies.filter(c.combat.attacks.can_hit)
			if lit.is_empty():
				return false
			eq(c.give_order({kind = &"target", uid = lit[-1].uid}), true)
	if i % 180 == 80 and c.has_order():
		eq(c.give_order({kind = &"auto"}), true)
	return true


func _fossa(at := Vector2.ZERO) -> Dictionary:
	return {kind = &"fossa", x = at.x, y = at.y}


func _in_prep(hero: StringName, store: SaveStore = null, number := 1) -> RunController:
	var c := RunController.new(store)
	c.start(4)
	var order: Array[StringName] = [hero]
	order.append_array(HEROES.filter(func(id: StringName) -> bool: return id != hero).slice(0, 2))
	c.choose_order(order)
	c.choose_card(c.state.offered[0])
	c.state.char_card = &""
	c.state.round = number
	c.state.oil = 200
	c.set_light(&"media")
	return c


func _fighting(hero: StringName, store: SaveStore = null, number := 1) -> RunController:
	var c := _in_prep(hero, store, number)
	c.ignite()
	return c


## Fermo e quasi immortale, alla distanza e dal lato dati. Le creature del round non arrivano più.
func _dummy(c: RunController, r: float, angle := 0.0) -> Enemy:
	c.combat._queue.clear()
	var e := c.combat.spawn(&"naufrago", angle, r)
	e.data = e.data.merged({velocita = 0.0, danno = 0}, true)
	e.hp = HUGE_HP
	e.max_hp = HUGE_HP
	# Le passive, che agiscono all'ingresso in una fascia, lo spingerebbero altrove.
	e.bands_entered.assign(Bands.ALL)
	return e


func _step(c: RunController, count: int) -> void:
	for i in count:
		c.combat.step()


func _win(c: RunController) -> void:
	c.combat.finished = true
	c.combat.won = true
	eq(c.finish_combat(), true)


func _finish(c: RunController) -> void:
	while not c.combat.finished:
		_step(c, 1)
	eq(c.finish_combat(), true)


## Mette in temp_dir() una partita scritta dalla 0.5.1.
func _put_0_5_1(name: String) -> void:
	FileAccess.open(temp_dir().path_join(SaveStore.RUN_FILE), FileAccess.WRITE) \
			.store_buffer(FileAccess.get_file_as_bytes("res://tests/salvataggi/versione_2_0.5.1_%s.dat" % name))


func _resumed(store: SaveStore) -> RunController:
	var c := RunController.new(store)
	eq(c.resume(), true, store.last_error)
	return c


## Le Fosse aperte dall'ultima volta.
func _fosse(c: RunController) -> Array:
	return _take(c, &"fossa")


## Perché le Fosse chieste dall'ultima volta non si sono aperte.
func _refusals(c: RunController) -> Array:
	return _take(c, &"fossa_refused").map(func(e: Dictionary) -> StringName: return e.why)


func _take(c: RunController, type: StringName) -> Array:
	var is_that := func(e: Dictionary) -> bool: return e.type == type
	var result := c.combat.events.filter(is_that)
	c.combat.events = c.combat.events.filter(func(e: Dictionary) -> bool: return not is_that.call(e))
	return result


func _hits(c: RunController) -> Array:
	return c.combat.events.filter(func(e: Dictionary) -> bool: return e.type == &"hit")


func _uids(c: RunController) -> Array:
	return _hits(c).map(func(e: Dictionary) -> int: return e.uid)


## Tutto ciò da cui dipende il seguito, come in test_fight_shopping.
func _picture(c: RunController) -> Dictionary:
	return TestFightShopping.new()._picture(c)


func _differences(a: Variant, b: Variant) -> Array[String]:
	return TestFightShopping.new()._differences(a, b)


const TestFightShopping := preload("res://tests/test_fight_shopping.gd")
