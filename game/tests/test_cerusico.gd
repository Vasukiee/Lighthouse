extends BandsCase
## Il Cerusico: bersaglio, Sutura, Quiete, Rattoppo, i tetti delle riparazioni, carte e artefatti con lui.
## Come si sceglie la squadra e le partite salvate prima di lui stanno in test_team.

const MODES: Array[StringName] = [&"stretta", &"media", &"larga"]
## Chi lo ha in squadra ma non combatte con lui.
const OTHERS: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
const START_HP := 10.0
## Un passo di Rattoppo con luce Larga e barra vuota.
const PATCH := 0.5 * TICK


## Chi ha meno salute, ovunque sia alla luce; a parità il primo comparso.
func test_hits_the_weakest() -> void:
	var c := _alone()
	_dummy(c, 1.0)
	var weak := _dummy(c, 7.0)
	weak.hp = 500.0
	_dummy(c, 2.0).hp = 500.0
	_dummy(c, 9.0).hp = 100.0
	var hits := _hits(c)
	eq(hits.map(func(event: Dictionary) -> int: return event.uid), [weak.uid])
	near(hits[0].amount, 25.0, 0.001, "sul Bordo niente bonus")
	near(c.attacks.attack_rate(), 1.5)


func test_home_is_the_heart() -> void:
	for mode in MODES:
		var c := _alone(mode)
		_dummy(c, 3.0)
		near(_hits(c)[0].amount, 25.0 * (1.0 + 0.3 * Bands.strength(mode)), 0.001, mode)


func test_ordered_target() -> void:
	var c := _alone()
	var weak := _dummy(c, 3.0)
	weak.hp = 500.0
	var chosen := _dummy(c, 6.0)
	c.step()
	eq(Orders.is_possible({kind = &"target", uid = chosen.uid}, &"cerusico"), true)
	for order: Dictionary in [{kind = &"fossa", x = 0.0, y = 0.0}, {kind = &"direction", angle = 1.0}]:
		eq(Orders.is_possible(order, &"cerusico"), false, order.kind)
	c.attacks.obey({kind = &"target", uid = chosen.uid})
	eq(c.attacks.targets(), [chosen] as Array[Enemy])
	_advance(c, 2.0)
	eq(c.attacks.targets(), [chosen] as Array[Enemy], "resta lui")
	chosen.r = 9.0
	c.step()
	eq(c.attacks.has_order(), false, "uscito dalla luce")
	eq(c.attacks.targets(), [weak] as Array[Enemy])
	chosen.r = 6.0
	c.step()
	eq(c.attacks.targets(), [weak] as Array[Enemy], "rientrato, non torna da solo")
	c.attacks.obey({kind = &"target", uid = chosen.uid})
	_kill(c, chosen)
	c.step()
	eq(c.attacks.targets(), [weak] as Array[Enemy], "morto lui, sceglie da solo")
	c.attacks.obey({kind = &"target", uid = weak.uid})
	c.attacks.obey({kind = &"auto"})
	eq(c.attacks.has_order(), false)


func test_suture() -> void:
	var c := _alone()
	c.state.hp = START_HP
	_kill(c, _dummy(c, 5.0))
	near(c.state.hp, START_HP + 2.0)
	eq(_events(c, &"suture").map(func(event: Dictionary) -> float: return event.amount), [2.0])
	c.damage(_dummy(c, 5.0), 2.0 * HUGE_HP, &"becchino")
	near(c.state.hp, START_HP + 2.0, 0.001, "non l'ha ucciso lui")
	# Al buio, con il Razzo, è lo stesso una sua uccisione.
	_kill(c, _dummy(c, 9.0))
	near(c.state.hp, START_HP + 4.0)
	for hero in OTHERS:
		c = _with_team([hero, &"cerusico"] + _rest(hero))
		c.state.hp = START_HP
		_kill(c, _dummy(c, 5.0))
		near(c.state.hp, START_HP, 0.001, "in supporto con %s no" % hero)


func test_suture_cap() -> void:
	# Livelli di Filo doppio, barra → quanto per uccisione, e in tutto.
	for case: Array in [[0, 0.0, 2.0, 30.0], [0, 0.5, 3.0, 30.0], [0, 1.0, 4.0, 30.0], [1, 0.0, 3.0, 35.0], [2, 1.0, 8.0, 40.0]]:
		var c := _alone()
		c.state.hero_upgrades[&"filo_doppio"] = case[0]
		c.state.growth[&"cerusico"] = case[1]
		c.state.hp = START_HP
		_kill(c, _dummy(c, 5.0))
		near(c.state.hp, START_HP + case[2], 0.001, str(case))
		for i in 40:
			_kill(c, _dummy(c, 5.0))
		near(c.state.hp, START_HP + case[3], 0.001, str(case))
		var count := _events(c, &"suture").size()
		_kill(c, _dummy(c, 5.0))
		eq(_events(c, &"suture").size(), count, "arrivato al tetto non si vede più il filo")


## Mai oltre la salute massima, e ciò che non serve non consuma il tetto.
func test_repairs_stop_at_full_health() -> void:
	var c := _alone()
	c.state.hp = c.state.max_hp() - 0.4
	for i in 30:
		_kill(c, _dummy(c, 5.0))
	near(c.state.hp, c.state.max_hp())
	near(c.total_repaired(), 0.4)
	c.state.hp = START_HP
	for i in 30:
		_kill(c, _dummy(c, 5.0))
	near(c.state.hp, START_HP + 29.6)
	c = _support(&"becchino")
	c.state.hp = c.state.max_hp()
	c.step()
	near(c.state.hp, c.state.max_hp())
	eq(c.patching, false, "a faro intero non si vedono toppe")


func test_quiete() -> void:
	for mode in MODES:
		for level: int in [0, 2]:
			var c := _alone(mode)
			c.state.hero_upgrades[&"sangue_freddo"] = level
			var outside := _dummy(c, 4.5)
			_advance(c, 10.0)
			var gain := 10.0 * (0.01 + 0.003 * level) * Bands.strength(mode)
			near(c.state.growth[&"cerusico"], gain, 0.0001, "%s, livello %d" % [mode, level])
			outside.r = 4.0
			_advance(c, 5.0)
			near(c.state.growth[&"cerusico"], gain, 0.0001, "qualcuno nel Cuore")
			_kill(c, outside)
			c.step()
			ok(c.finished, "senza nessuno il round è finito")


## Serve che almeno un nemico sia comparso, e la barra non passa il pieno.
func test_quiete_needs_someone_to_have_come() -> void:
	var c := _alone()
	c._queue.append({t = 1.0, kind = &"naufrago", angle = 0.0})
	_advance(c, 1.0)
	eq(c.state.growth[&"cerusico"], 0.0)
	_advance(c, 1.0)
	ok(c.state.growth[&"cerusico"] > 0.0)
	c.state.growth[&"cerusico"] = 0.9999
	_advance(c, 1.0)
	eq(c.state.growth[&"cerusico"], 1.0)
	for e: Enemy in c.enemies.duplicate():
		_kill(c, e)
	var dummy := _dummy(c, 5.0)
	c.step()
	near(c.state.hp, HUGE_HP)
	c.events.clear()
	c.attacks._attack_t = 0.0
	near(_hits(c)[0].amount, 25.0 * 1.5, 0.001, "a barra piena +50%%, su %s" % dummy.kind)


## Di supporto Quiete non sale; quando combatte non c'è Rattoppo.
func test_each_part_in_its_turn() -> void:
	var c := _support(&"becchino")
	_advance(c, 5.0)
	eq(c.state.growth[&"cerusico"], 0.0)
	c = _alone()
	c.state.hp = START_HP
	_dummy(c, 5.0)
	_advance(c, 5.0)
	near(c.state.hp, START_HP)


func test_rattoppo() -> void:
	for hero in OTHERS:
		for mode in MODES:
			var c := _support(hero, mode)
			c.state.growth[&"cerusico"] = 0.5
			_advance(c, 4.0)
			near(c.state.hp, START_HP + 4.0 * 0.5 * 1.25 * Bands.strength(mode), 0.001, "%s, %s" % [hero, mode])
			eq(c.patching, true)


## Appena qualcuno entra nel Cuore si ferma, e quando esce riparte.
func test_rattoppo_stops_with_someone_in_the_heart() -> void:
	var c := _support(&"guardiano")
	var e := _dummy(c, 4.01)
	c.step()
	near(c.state.hp, START_HP + PATCH)
	e.r = 4.0
	_advance(c, 3.0)
	near(c.state.hp, START_HP + PATCH)
	eq([c.heart_empty, c.heart_calm, c.patching], [false, false, false])
	e.r = 4.5
	c.step()
	near(c.state.hp, START_HP + 2.0 * PATCH)
	eq([c.heart_empty, c.heart_calm, c.patching], [true, true, true])


## Con chi non c'è, o con gli eroi spenti, il faro non recupera nulla.
func test_no_rattoppo_without_him() -> void:
	var c := _with_team([&"becchino", &"veggente", &"guardiano"])
	c.state.hp = START_HP
	_dummy(c, 5.0)
	_advance(c, 2.0)
	near(c.state.hp, START_HP)
	c = _support(&"becchino")
	c.attackers_enabled = false
	_advance(c, 2.0)
	near(c.state.hp, START_HP)


func test_rattoppo_cap() -> void:
	for voices: bool in [false, true]:
		var c := _support(&"veggente", &"stretta", [&"voci_nella_nebbia"] if voices else [])
		_advance(c, 4.0)
		near(c.state.hp, START_HP + 4.0 * 1.0 * (2.0 if voices else 1.0), 0.001, "Voci: %s" % voices)
		_advance(c, 60.0)
		near(c.state.hp, START_HP + (60.0 if voices else 30.0), 0.001, "Voci: %s" % voices)
		eq(c.patching, false, "arrivato al tetto si spegne")


## Tutte insieme, le riparazioni non passano mai il tetto unico. Catrame e Occhi chiusi non contano.
func test_shared_cap() -> void:
	# Con Emostasi il tetto della Sutura raddoppia e quello unico sale.
	for case: Array in [[[], 3, 45.0], [[&"emostasi"], 0, 60.0], [[&"emostasi"], 3, 90.0]]:
		var c := _with_team([&"cerusico", &"becchino", &"veggente"], &"larga", case[0] + [&"occhi_chiusi"])
		c.state.hero_upgrades[&"filo_doppio"] = case[1]
		c.state.artifact = &"catrame"
		# Un faro grande, per non fermarsi alla salute piena.
		c.state.upgrades[&"mura"] = 5
		c.state.hp = START_HP
		c.use_artifact()
		for i in 90:
			_kill(c, _dummy(c, 5.0))
		near(c.total_repaired(), case[2], 0.001, str(case))
		near(c.state.hp, START_HP + 20.0 + case[2] + 30.0, 0.001, str(case))
	var c := _support(&"becchino", &"stretta", [&"terra_di_sutura"])
	for i in 45:
		_kill_stuck(c)
	near(c.state.hp, START_HP + 45.0)
	_advance(c, 60.0)
	near(c.state.hp, START_HP + 60.0, 0.001, "al Rattoppo restano solo 15 dei suoi 30")


func test_ricucire() -> void:
	var c := _with_team([&"cerusico", &"veggente", &"guardiano"], &"larga", [&"ricucire"])
	eq(Abilities.home_bands(c.state, &"cerusico"), [&"cuore", &"centro"] as Array[StringName])
	for place: StringName in PLACES:
		var damage := 20.0 * (1.3 if place in [&"cuore", &"centro"] else 1.0)
		if place != &"":
			near(20.0 * (1.0 + Abilities.home_damage(c.state, place)), damage, 0.001, place)
	# Chi è nel Centro non ferma Quiete.
	_dummy(c, PLACES.centro)
	_advance(c, 1.0)
	near(c.state.growth[&"cerusico"], 0.01, 0.0001)


func test_mano_ferma() -> void:
	var c := _with_team([&"cerusico", &"becchino", &"veggente"], &"larga", [&"mano_ferma"])
	_dummy(c, 5.0)
	var second := _dummy(c, 6.0)
	second.hp = 600.0
	var first := _dummy(c, 7.0)
	first.hp = 500.0
	var hits := _hits(c)
	eq(hits.map(func(event: Dictionary) -> int: return event.uid), [first.uid, second.uid])
	near(hits[1].amount, hits[0].amount * 0.3, 0.01, "tra i due è scattata un po' di Quiete")
	# Anche il secondo, se muore, è ucciso da lui.
	c.state.hp = START_HP
	second.hp = 1.0
	first.hp = 0.5
	c.attacks._attack_t = 0.0
	c.step()
	near(c.state.hp, START_HP + 4.0, 0.01)


## Con il Becchino attivo a bloccare è la Fossa, con il Cerusico sono le Mani.
func test_terra_di_sutura() -> void:
	for active: StringName in [&"becchino", &"cerusico"]:
		var c := _pair(active, &"becchino", [&"terra_di_sutura"])
		var own := 2.0 if active == &"cerusico" else 0.0
		c.attackers_enabled = true
		var free := _dummy(c, 5.0)
		_kill(c, free)
		near(c.state.hp, START_HP + own, 0.001, active)
		var stuck := _dummy(c, 3.0, 0.0, false)
		c.step()
		eq(c.is_stuck(stuck), true, active)
		_kill(c, stuck)
		near(c.state.hp, START_HP + 2.0 * own + 1.0, 0.001, active)


func test_ossa_e_filo() -> void:
	for active: StringName in [&"becchino", &"cerusico"]:
		for with_card: bool in [false, true]:
			var c := _pair(active, &"becchino", [&"ossa_e_filo", &"marea_calma"] if with_card else [])
			var e := _dummy(c, 3.0)
			e.stun_t = 1.0
			c.step()
			eq([c.heart_empty, c.heart_calm], [false, with_card], active)
			eq(c.state.growth[&"cerusico"] > 0.0, with_card and active == &"cerusico", active)
			eq(c.state.hp > START_HP, with_card and active == &"becchino", active)
			# Se c'è anche uno libero, il Cuore non è vuoto.
			_dummy(c, 2.0)
			c.step()
			eq(c.heart_calm, false, active)


## Con Ossa e filo il Cuore vale come vuoto solo per Quiete e Rattoppo: non per le sincronie col Guardiano.
func test_ossa_e_filo_does_not_help_the_other_cards() -> void:
	var c := _with_team([&"cerusico", &"becchino", &"guardiano"], &"larga", [&"ossa_e_filo", &"marea_calma", &"luce_pulita"])
	var stuck := _dummy(c, 3.0)
	stuck.stun_t = 100.0
	var far := _dummy(c, 7.0)
	c.step()
	eq([c.heart_empty, c.heart_calm], [false, true])
	ok(c.state.growth[&"cerusico"] > 0.0, "Quiete sì")
	near(far.slow, 0.0, 0.0001, "Luce pulita no")
	near(c.attacks.attack_rate(), 1.5, 0.0001, "Marea calma no")
	stuck.r = 5.0
	c.step()
	near(far.slow, 0.15)
	near(c.attacks.attack_rate(), 1.5 * 1.15)


func test_diagnosi() -> void:
	for active: StringName in [&"veggente", &"cerusico"]:
		var c := _pair(active, &"veggente", [&"diagnosi"])
		var own := 2.0 if active == &"cerusico" else 0.0
		_kill(c, _dummy(c, 5.0))
		near(c.state.hp, START_HP + own, 0.001, "né Marchio né colpi, %s" % active)
		var e := _dummy(c, 5.0, 0.0, false)
		if active == &"cerusico":
			# Marchiato entrando nel Centro.
			c.step()
			eq(c.is_marked(e), true)
		else:
			_advance(c, 0.6)
			ok(e.hits_in_row >= 2)
			c.state.hp = START_HP
		_kill(c, e)
		# Un po' di Quiete rafforza già la seconda Sutura.
		near(c.state.hp, START_HP + 2.0 * own + 1.0, 0.01, active)


func test_sangue_amaro() -> void:
	for active: StringName in [&"veggente", &"cerusico"]:
		for with_card: bool in [false, true]:
			var c := _pair(active, &"veggente", [&"sangue_amaro"] if with_card else [])
			var boss := c.spawn(&"palombaro", 0.0, 7.0)
			var other := _dummy(c, 7.0)
			other.hp = 1.0
			for half: Array in [[0.5, 0.0], [0.499, 0.15]]:
				boss.hp = boss.max_hp * half[0]
				near(c.attacks.vulnerability(boss), half[1] if with_card else 0.0, 0.001, "%s a %s" % [active, half[0]])
			near(c.attacks.vulnerability(other), 0.0, 0.001, "solo i boss")
	# Con il Marchio più forte resta il limite del gioco.
	var c := _pair(&"cerusico", &"veggente", [&"sangue_amaro", &"voci_nella_nebbia"])
	c.state.growth[&"veggente"] = 1.0
	var boss := c.spawn(&"palombaro", 0.0, 5.0)
	c.step()
	boss.hp = 1.0
	near(c.attacks.vulnerability(boss), 0.5)


func test_marea_calma() -> void:
	for active: StringName in [&"guardiano", &"cerusico"]:
		var c := _pair(active, &"guardiano", [&"marea_calma"])
		var rate: float = Db.character(active).colpi_s
		var e := _dummy(c, 5.0)
		c.step()
		near(c.attacks.attack_rate(), rate * 1.15, 0.001, active)
		e.r = 3.0
		c.step()
		near(c.attacks.attack_rate(), rate, 0.001, active)


func test_luce_pulita() -> void:
	for active: StringName in [&"guardiano", &"cerusico"]:
		for mode: StringName in [&"media", &"larga"]:
			var c := _pair(active, &"guardiano", [&"luce_pulita"], mode)
			var edge := _dummy(c, c.light - 1.0)
			_dummy(c, 5.0 if mode == &"larga" else 9.0)
			c.step()
			near(edge.slow, 0.15 * Bands.strength(mode), 0.001, "%s, %s" % [active, mode])
			for e in c.enemies:
				eq(e.slow > 0.0, e == edge)
			var heart := _dummy(c, 3.0)
			c.step()
			near(edge.slow, 0.0, 0.001, "qualcuno nel Cuore")
			_kill(c, heart)
			c.state.upgrades[&"sale"] = 5
			c.state.artifact = &"cassa_di_sale"
			c.use_artifact()
			c.step()
			near(edge.slow, Db.rules().limiti.rallentamento, 0.001, "entro il limite")


## Combatte il terzo, e i due della carta aiutano: a bloccare sono le Mani, a marchiare è il Marchio.
func test_synergies_with_the_third() -> void:
	for third: StringName in [&"veggente", &"guardiano"]:
		var c := _with_third(third, [&"terra_di_sutura"], &"stretta")
		var stuck := _dummy(c, 3.0, 0.0, false)
		c.step()
		eq(c.is_stuck(stuck), true, third)
		_kill(c, stuck)
		near(c.state.hp, START_HP + 1.0, 0.001, third)
		c = _with_third(third, [&"ossa_e_filo"], &"stretta")
		_dummy(c, 3.0, 0.0, false)
		_advance(c, 1.0)
		near(c.state.hp, START_HP + 20.0 * PATCH * Bands.strength(&"stretta"), 0.001, "%s: ripara finché le Mani lo tengono" % third)
	for third: StringName in [&"becchino", &"guardiano"]:
		var c := _with_third(third, [&"diagnosi"])
		var marked := _dummy(c, 5.0, 0.0, false)
		_dummy(c, 3.0)
		c.step()
		_kill(c, marked)
		near(c.state.hp, START_HP + 1.0, 0.001, third)
		c = _with_third(third, [&"sangue_amaro"])
		var boss := c.spawn(&"palombaro", 0.0, 7.0)
		boss.hp = boss.max_hp * 0.4
		near(c.attacks.vulnerability(boss), 0.15, 0.001, third)
	for third: StringName in [&"becchino", &"veggente"]:
		var c := _with_third(third, [&"luce_pulita", &"marea_calma"])
		var edge := _dummy(c, 7.0)
		c.step()
		near(edge.slow, 0.15, 0.001, third)
		near(c.attacks.attack_rate(), Db.character(third).colpi_s, 0.001, "%s: Marea calma è solo dei suoi due" % third)


## Il faro ferito, con `third` che combatte e i due di `cards` che aiutano.
func _with_third(third: StringName, cards: Array, mode := &"larga") -> Combat:
	var c := _with_team([third] + Db.card(cards[0]).di, mode, cards)
	c.state.hp = START_HP
	return c


## Toglie la salute di fine round, non quella ricucita combattendo.
func test_olio_nero() -> void:
	for active: StringName in [&"becchino", &"cerusico"]:
		var controller := RunController.new()
		controller.start(5)
		controller.choose_order([active, &"cerusico" if active == &"becchino" else &"becchino", &"veggente"] as Array[StringName])
		controller.choose_card(controller.state.offered[0])
		controller.state.cards.assign([&"olio_nero"])
		controller.state.hp = START_HP
		controller.ignite()
		var c := controller.combat
		c._queue.clear()
		_kill(c, _dummy(c, 5.0))
		_dummy(c, 5.0)
		_advance(c, 2.0)
		var healed := c.state.hp
		ok(healed > START_HP, active)
		c.finished = true
		c.won = true
		controller.finish_combat()
		near(controller.state.hp, healed, 0.001, active)


## Lanterna: +30% ovunque, ma Quiete guarda sempre il Cuore.
func test_with_lanterna() -> void:
	var c := _alone()
	c.state.artifact = &"lanterna_rossa"
	var e := _dummy(c, 7.0)
	eq(c.use_artifact(), true)
	near(_hits(c)[0].amount, 25.0 * 1.3, 0.01)
	var before: float = c.state.growth[&"cerusico"]
	_advance(c, 1.0)
	near(c.state.growth[&"cerusico"] - before, 0.01, 0.0001, "sul Bordo non ferma Quiete")
	e.r = 3.0
	before = c.state.growth[&"cerusico"]
	_advance(c, 1.0)
	near(c.state.growth[&"cerusico"], before)


## Il Rattoppo non agisce su chi entra: la Conchiglia per lui non serve, e non si consuma.
func test_with_conchiglia() -> void:
	var c := _with_team([&"veggente", &"cerusico", &"guardiano"], &"stretta")
	c.state.artifact = &"conchiglia"
	_dummy(c, 3.0)
	c.step()
	eq(c.use_artifact(), false)
	eq(c.artifact_used, false)
	c = _with_team([&"veggente", &"cerusico", &"guardiano"])
	c.state.artifact = &"conchiglia"
	_dummy(c, 7.0)
	c.step()
	eq(c.use_artifact(), true, "per la Risacca sì")


## La Campana svuota il Cuore, e il faro ricomincia a ripararsi.
func test_with_campana() -> void:
	var c := _support(&"becchino")
	c.state.artifact = &"campana"
	# Sotto il 30% la Campana suonerebbe da sola.
	c.state.hp = 40.0
	_dummy(c, 3.0)
	_advance(c, 1.0)
	near(c.state.hp, 40.0)
	eq(c.use_artifact(), true)
	_advance(c, 1.0)
	ok(c.state.hp > 40.1)


func test_with_catrame() -> void:
	var c := _support(&"becchino")
	c.state.artifact = &"catrame"
	eq(c.use_artifact(), true)
	near(c.state.hp, START_HP + 20.0)
	_advance(c, 70.0)
	near(c.state.hp, START_HP + 50.0, 0.001, "il Rattoppo ha ancora tutto il suo tetto")


## Un round intero con lui, attivo e di supporto: stesso esito a ogni velocità.
func test_same_result_at_any_speed() -> void:
	for active: StringName in [&"cerusico", &"guardiano"]:
		var expected := {}
		for pace: Array in [[1, [TICK]], [1, [1.0 / 60.0]], [2, [0.25, 0.001]], [4, [1.0 / 60.0]], [4, [0.25, 0.03, 0.0, 0.11]]]:
			var c := _real_round(active).combat
			var ticker := Ticker.new()
			ticker.speed = pace[0]
			var calls := 0
			while not c.finished and calls < 20000:
				ticker.advance(c, pace[1][calls % pace[1].size()])
				calls += 1
			var outcome := {state = c.state.to_dict(), repaired = c.repaired, t = c.t}
			if expected.is_empty():
				expected = outcome
				ok(c.total_repaired() > 1.0, "%s: ha riparato qualcosa" % active)
			eq(outcome, expected, "%s, %s" % [active, pace])


## Chiusa e riaperta in un momento qualsiasi, la partita finisce identica e i tetti non ripartono.
func test_same_result_after_resuming() -> void:
	for active: StringName in [&"cerusico", &"guardiano"]:
		var store := SaveStore.new(temp_dir())
		var c := _real_round(active, store)
		var next := 40
		while not c.combat.finished:
			c.combat.step()
			if c.combat.tick == next and not c.combat.finished:
				next += 151
				if active == &"cerusico" and not c.combat.enemies.is_empty():
					c.give_order({kind = &"target", uid = c.combat.enemies[-1].uid})
				c.save_fight()
				var again := RunController.new(SaveStore.new(temp_dir()))
				eq(again.resume(), true)
				eq([again.combat.tick, again.combat.repaired, again.state.to_dict()],
						[c.combat.tick, c.combat.repaired, c.state.to_dict()], "%s, passo %d" % [active, c.combat.tick])
				c = again
		var whole := _real_round(active)
		if active == &"guardiano":
			while not whole.combat.finished:
				whole.combat.step()
			# Senza salvataggi non arrivano Nemesi.
			c.state.nemeses.rolls = []
			eq(c.state.to_dict(), whole.state.to_dict(), "come se non si fosse mai chiusa")


## Il round 10, con un boss, acceso con la luce Media e il faro ferito.
func _real_round(active: StringName, store: SaveStore = null) -> RunController:
	var c := RunController.new(store)
	c.start(8)
	var s := c.state
	s.char_order.assign([&"veggente", active, &"guardiano" if active == &"cerusico" else &"cerusico"])
	s.round = 10
	s.phase = &"prep"
	s.light_mode = &"media"
	s.cards.assign([&"marea_calma", &"luce_pulita"])
	for id: StringName in s.upgrades:
		s.upgrades[id] = 2
	s.hp = 60.0
	c.ignite()
	return c


## Il Cerusico attivo, con due che per lui non fanno nulla.
func _alone(mode := &"larga") -> Combat:
	return _with_team([&"cerusico", &"veggente", &"guardiano"], mode)


## `active` combatte e il Cerusico aiuta, con il faro ferito e qualcuno lontano che tiene aperto il round.
func _support(active: StringName, mode := &"larga", cards: Array = []) -> Combat:
	var c := _with_team([active, &"cerusico"] + _rest(active), mode, cards)
	c.state.hp = START_HP
	_dummy(c, 13.0)
	return c


## Il Cerusico e `partner`, con `active` che combatte e il faro ferito.
func _pair(active: StringName, partner: StringName, cards: Array, mode := &"larga") -> Combat:
	var other := partner if active == &"cerusico" else &"cerusico"
	var c := _with_team([active, other] + _rest(partner), mode, cards)
	c.state.hp = START_HP
	return c


## Un terzo che completa la squadra.
func _rest(hero: StringName) -> Array:
	return OTHERS.filter(func(id: StringName) -> bool: return id != hero).slice(0, 1)


func _kill_stuck(c: Combat) -> void:
	var e := _dummy(c, 5.0)
	e.stun_t = 1.0
	_kill(c, e)
