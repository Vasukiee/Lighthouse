extends BandsCase
## Il Cieco: il buio come fascia, la lampada che si spegne, il Silenzio, il dito, i potenziamenti e le carte. Come si
## sblocca sta in test_team, e dove si vede in test_cieco_ui.

const ME := &"cieco"
const OFF_S := 3.0
const DAMAGE := 30.0


## Prima chi colpisce il faro, poi il più vicino nel buio, poi il più vicino. Oltre i nove metri non sente nessuno.
func test_whom_he_hears() -> void:
	var c := _alone(&"media")
	_dummy(c, 9.1)
	c.step()
	eq(c.attacks.targets(), [] as Array[Enemy], "troppo lontano")
	var lit := _dummy(c, 3.0)
	c.step()
	eq(c.attacks.targets(), [lit] as Array[Enemy])
	var far := _dummy(c, 8.9)
	c.step()
	eq(c.attacks.targets(), [far] as Array[Enemy])
	var dark := _dummy(c, 6.5)
	c.step()
	eq(c.attacks.targets(), [dark] as Array[Enemy])
	_dummy(c, 0.5)
	c.step()
	eq(c.attacks.targets()[0].r, 0.5)
	near(c.attacks.attack_rate(), 1.25)


func test_damage_in_the_dark() -> void:
	for mode: StringName in Db.LIGHT_MODES:
		for r: float in [3.0, 8.5]:
			var c := _alone(mode)
			_dummy(c, r)
			near(_hits(c)[0].amount, DAMAGE * (1.0 + (0.3 * Bands.strength(mode) if r > 8.0 else 0.0)), 0.001, "%s a %s" % [mode, r])


func test_deaths_in_the_dark_fill_the_bar() -> void:
	for level: int in [0, 2]:
		for mode: StringName in Db.LIGHT_MODES:
			for r: float in [3.0, 8.5]:
				var c := _alone(mode)
				c.state.hero_upgrades[&"abitudine"] = level
				_kill(c, _dummy(c, r))
				var by_light: float = {&"stretta": 0.5, &"media": 1.0, &"larga": 1.5}[mode]
				near(c.state.growth[ME], by_light * (0.008 + 0.004 * level) if r > 4.0 else 0.0, 0.00001, "più luce, più in fretta")


## Sente fino a nove metri, e sempre due oltre la luce: con la Larga e la Lente gli resta un po' di buio. A lampada spenta
## valgono i nove.
func test_hears_beyond_a_wide_light() -> void:
	for case: Array in [[&"stretta", 0, [], 9.0], [&"media", 0, [], 9.0], [&"larga", 0, [], 10.0], [&"larga", 5, [], 12.0],
			[&"larga", 0, [&"udito_fine"], 12.0], [&"stretta", 0, [&"udito_fine"], 11.0]]:
		var c := _alone(case[0], case[2])
		c.state.upgrades[&"lente"] = case[1]
		c.light = c._effective_light()
		c.attacks._attack_t = INF
		near(c.light + c.attacks.beyond_light_m(), case[3], 0.0001, str(case))
		var e := _dummy(c, case[3] - 0.1)
		c.step()
		eq(c.attacks.can_hit(e), true, str(case))
		e.r = case[3] + 0.1
		eq(c.attacks.can_hit(e), false, str(case))
	var off := _alone(&"larga")
	off.attacks._attack_t = INF
	_dummy(off, 5.0)
	_turn_off(off)
	off.step()
	near(off.attacks.beyond_light_m(), 9.0)


# --- La lampada ---

## Spenta per tre secondi: la luce non c'è e chi cammina torna indietro, al suo passo. Poi riprende.
func test_lamp_off_sends_them_back() -> void:
	var c := _alone()
	c.attacks._attack_t = INF
	var e := _walker(c, 5.0)
	c.step()
	eq(c.attacks.lamp_ready(), true)
	c.attacks.obey({kind = &"spegni"})
	c.step()
	eq(_events(c, &"lamp_off").map(func(event: Dictionary) -> bool: return event.alone), [false])
	var from := e.r
	_advance(c, OFF_S - TICK)
	eq(c.light, 0.0)
	eq(c.band_of(e), &"")
	_advance(c, TICK)
	near(e.r, from + OFF_S * e.data.velocita, 0.0001)
	eq(_events(c, &"lamp_on").size(), 1)
	c.step()
	near(c.light, 8.0)
	ok(e.r < from + OFF_S * e.data.velocita, "torna ad avvicinarsi")


func test_nobody_walks_beyond_the_sea() -> void:
	var c := _alone()
	c.attacks._attack_t = INF
	var e := _walker(c, 13.9)
	_turn_off(c)
	_advance(c, 1.0)
	near(e.r, Db.rules().luce.comparsa_m)


func test_lamp_waits_to_be_turned_off_again() -> void:
	for case: Array in [[0.0, 0, 21.0], [1.0, 0, 15.0], [0.5, 0, 18.0], [1.0, 3, 9.0]]:
		var c := _alone()
		c.attacks._attack_t = INF
		c.state.growth[ME] = case[0]
		c.state.hero_upgrades[&"stoppino_bagnato"] = case[1]
		_dummy(c, 5.0)
		_turn_off(c)
		eq(c.attacks.can_obey({kind = &"spegni"}), false)
		_advance(c, OFF_S)
		eq(c.attacks.is_lamp_off(), false)
		near(c.attacks.lamp_charge(), 0.0)
		_advance(c, case[2] - 2.0 * TICK)
		eq(c.attacks.lamp_ready(), false, str(case))
		_advance(c, 3.0 * TICK)
		eq(c.attacks.lamp_ready(), true, str(case))


## Da solo la spegne quando qualcuno arriva al faro, non prima.
func test_turns_it_off_alone() -> void:
	var c := _alone()
	c.attacks._attack_t = INF
	var e := _walker(c, 2.0)
	while c.attacks.lamp_ready():
		c.step()
		ok(c.tick < 100)
	eq(c.is_at_tower(e), true)
	eq(_events(c, &"lamp_off")[0].alone, true)
	_advance(c, 1.0)
	ok(e.r > 1.0)


## A lampada spenta il Cuore non c'è: il Rattoppo, che lo aspetta vuoto, sta fermo anche senza nessuno vicino.
func test_passives_while_it_is_off() -> void:
	var c := _with_team([ME, &"guardiano", &"cerusico"])
	c.attacks._attack_t = INF
	c.state.hp = 10.0
	_dummy(c, 5.0)
	c.step()
	eq(c.patching, true)
	_turn_off(c)
	c.step()
	eq(c.is_lamp_out(), true)
	eq(c.heart_empty, false)
	eq(c.patching, false)
	_advance(c, OFF_S)
	eq(c.is_lamp_out(), false)
	eq(c.patching, true)


## La Campana respinge chi è vicino anche se non si vede.
func test_bell_while_it_is_off() -> void:
	var c := _alone()
	c.state.artifact = &"campana"
	c.attacks._attack_t = INF
	var near_one := _dummy(c, 1.5)
	var far := _dummy(c, 5.0)
	_turn_off(c)
	c.step()
	eq(c.band_of(near_one), &"")
	eq(c.use_artifact(), true)
	ok(near_one.push_left_m > 0.0)
	eq(far.push_left_m, 0.0)


## L'Ampolla fa luce da sé anche a lampada spenta. Le creature tornano indietro lo stesso.
func test_ampoule_while_it_is_off() -> void:
	var c := _alone(&"stretta")
	c.state.artifact = &"ampolla"
	c.attacks._attack_t = INF
	var e := _walker(c, 6.0)
	_turn_off(c)
	c.step()
	eq(c.light, 0.0)
	eq(c.use_artifact(), true)
	c.step()
	near(c.light, 8.0)
	eq(c.is_band_lit_for_helpers(&"cuore"), false)
	var from := e.r
	c.step()
	ok(e.r > from)


func test_the_wreck_stops() -> void:
	var s := RunState.new_run(5)
	s.char_order.assign([&"becchino", ME, &"veggente"])
	s.boss_order.assign([&"banco", &"relitto", &"soffio"])
	s.round = 10
	s.light_mode = &"larga"
	s.hp = HUGE_HP
	var c := Combat.new(s, RoundGen.generate(s))
	c.step()
	var ship := c.wreck.ship
	c.attacks._attack_t = INF
	_turn_off(c)
	c.step()
	var from := ship.r
	_advance(c, 1.0)
	near(ship.r, from, 0.0001)
	_advance(c, OFF_S)
	ok(ship.r < from)


func test_order_is_only_his() -> void:
	eq(Orders.kind_for(ME), &"spegni")
	eq(Orders.is_possible({kind = &"spegni"}, ME), true)
	eq(Orders.is_possible({kind = &"spegni"}, &"becchino"), false)
	eq(Orders.is_possible({kind = &"spegni", x = 1.0}, ME), false)
	eq(Orders.is_standing_possible({kind = &"spegni"}, ME), false, "non resta in mano")


# --- Il dito ---

## Aiuta con ogni luce, e chi combatte colpisce un poco oltre: fino al limite.
func test_points_into_the_dark() -> void:
	for case: Array in [[&"larga", 0.0, 0.5], [&"media", 0.0, 0.75], [&"stretta", 0.0, 0.8], [&"larga", 1.0, 0.75]]:
		var c := _with_team([&"becchino", ME, &"cerusico"], case[0])
		c.state.growth[ME] = case[1]
		eq(Abilities.is_passive_on(c.state, ME), true)
		near(c.attacks.beyond_light_m(), case[2], 0.0001, str(case))
		var e := _dummy(c, c.state.light + case[2] - 0.01)
		c.step()
		eq(c.attacks.can_hit(e), true)
		eq(c.attacks.can_trap(e), false, "la Fossa resta alla luce")
		e.r += 0.02
		eq(c.attacks.can_hit(e), false)
	near(_with_team([&"becchino", &"veggente", &"cerusico"]).attacks.beyond_light_m(), 0.0)


# --- Le carte sue ---

func test_sharp_ears() -> void:
	var c := _alone(&"media", [&"udito_fine"])
	var e := _dummy(c, 10.9)
	c.step()
	eq(c.attacks.can_hit(e), true)
	e.r = 11.1
	eq(c.attacks.can_hit(e), false)


func test_half_light() -> void:
	for r: float in [7.0, 5.0]:
		var c := _alone(&"larga", [&"penombra"])
		var e := _dummy(c, r)
		near(_hits(c)[0].amount, DAMAGE * (1.3 if r == 7.0 else 1.0), 0.001)
		_kill(c, e)
		eq(c.state.growth[ME] > 0.0, r == 7.0)


func test_long_night() -> void:
	var c := _alone(&"larga", [&"notte_lunga"])
	c.attacks._attack_t = INF
	_dummy(c, 5.0)
	_turn_off(c)
	_advance(c, OFF_S + 1.45)
	eq(c.attacks.is_lamp_off(), true)
	_advance(c, 0.1)
	eq(c.attacks.is_lamp_off(), false)


# --- Le carte in coppia ---

func test_buried_in_the_dark() -> void:
	_each_way(&"sepolti_al_buio", &"becchino", func(c: Combat) -> void:
		for r: float in [5.0, 8.3]:
			c.state.growth[ME] = 0.0
			c.state.growth[&"becchino"] = 0.0
			var e := _dummy(c, r)
			c.step()
			c.damage(e, 2.0 * HUGE_HP, &"cerusico")
			near(c.state.growth[&"becchino"], 0.02 if r > 8.0 else 0.0, 0.00001)
			ok(c.state.growth[ME] >= (0.02 if r > 8.0 else 0.0)))


func test_muddy_steps() -> void:
	_each_way(&"passi_nel_fango", &"becchino", func(c: Combat) -> void:
		for kind: StringName in [&"naufrago", &"soffio"]:
			var e := _still(c, 8.3, kind)
			c.attacks._attack(e, 1)
			near(e.stun_t, 0.25 if e.is_boss else 0.5)
			e.stun_t = 0.0
			c.attacks._attack(e, 1)
			near(e.stun_t, 0.0, 0.0001, "una volta sola")
		var lit := _still(c, 5.0)
		c.attacks._attack(lit, 1)
		near(lit.stun_t, 0.0))


func test_blind_look() -> void:
	_each_way(&"sguardo_cieco", &"veggente", func(c: Combat) -> void:
		near(c.attacks.vulnerability(_still(c, 8.3)) - c.attacks.vulnerability(_still(c, 5.0)), 0.15))


func test_distant_voices() -> void:
	_each_way(&"voci_lontane", &"veggente", func(c: Combat) -> void:
		for kind: StringName in [&"naufrago", &"soffio"]:
			var e := _still(c, 5.0, kind)
			c.step()
			near(e.hp, e.max_hp * (0.98 if e.is_boss else 0.95), 1.0)
			e.r = 9.0
			c.step()
			e.r = 5.0
			c.step()
			near(e.hp, e.max_hp * (0.98 if e.is_boss else 0.95), 1.0, "una volta sola"))


func test_low_lamp() -> void:
	for mode: StringName in Db.LIGHT_MODES:
		var plain := _with_team([&"guardiano", ME, &"cerusico"], mode)
		var with_card := _with_team([&"guardiano", ME, &"cerusico"], mode, [&"lume_basso"])
		for c: Combat in [plain, with_card]:
			_dummy(c, 3.0)
		near(_hits(with_card)[0].amount - _hits(plain)[0].amount, 24.0 * {&"stretta": 0.3, &"media": 0.2, &"larga": 0.0}[mode], 0.001, mode)
	_each_way(&"lume_basso", &"guardiano", func(_c: Combat) -> void: pass)


## Il Cieco dice al Guardiano chi arriva: il suo raggio colpisce anche nel buio, fino a nove metri dal faro. Da solo, o con un
## altro che combatte, niente; e non si somma a ciò che già porta oltre la luce.
func test_before_the_beam() -> void:
	var card: Array = [&"prima_del_raggio"]
	for mode: StringName in Db.LIGHT_MODES:
		var c := _with_team([&"guardiano", ME, &"cerusico"], mode, card)
		c.attacks._attack_t = INF
		near(c.attacks.beyond_light_m(), 9.0 - c.light, 0.0001, mode)
		var e := _dummy(c, 8.9)
		c.step()
		eq([c.attacks.can_hit(e), c.attacks.can_trap(e), e.lit, c.is_in_dark(e)], [true, false, false, true], "colpito, ma resta al buio")
		e.r = 9.1
		eq(c.attacks.can_hit(e), false)
		c.events.clear()
		c.attacks._attack(e, 1)
		c.attacks._attack(e, 1)
		var hits := _events(c, &"hit")
		near(hits[0].amount, hits[1].amount, 0.0001, "il primo colpo è come gli altri")
	for team: Array in [[ME, &"guardiano", &"cerusico"], [&"cerusico", ME, &"guardiano"]]:
		var with_card := _with_team(team, &"media", card)
		var plain := _with_team(team, &"media")
		eq(with_card.state.synergy_on(card[0]), false, str(team))
		near(with_card.attacks.beyond_light_m(), plain.attacks.beyond_light_m(), 0.0001, str(team))


## A luce spenta nemmeno il Guardiano colpisce: dal Cieco ha solo la direzione.
func test_before_the_beam_needs_the_lamp() -> void:
	var c := _with_team([&"guardiano", ME, &"cerusico"], &"media", [&"prima_del_raggio"])
	c.light = 0.0
	near(c.attacks.beyond_light_m(), 0.0)


## Passato il Guardiano la carta non farebbe più niente, e non si propone.
func test_before_the_beam_is_offered_only_in_time() -> void:
	for case: Array in [[[ME, &"guardiano", &"cerusico"], 1, true], [[&"guardiano", ME, &"cerusico"], 6, false],
			[[&"cerusico", &"guardiano", ME], 11, false], [[&"cerusico", ME, &"guardiano"], 6, true]]:
		var s := RunState.new_run(3)
		s.char_order.assign(case[0])
		s.round = case[1]
		eq(&"prima_del_raggio" in Deck._pool(s, &"sincronia", []), case[2], str(case))


func test_black_bandages() -> void:
	_each_way(&"bende_nere", &"cerusico", func(c: Combat) -> void:
		for r: float in [5.0, 8.3]:
			c.state.hp = 10.0
			var e := _dummy(c, r)
			c.damage(e, 2.0 * HUGE_HP, &"becchino")
			near(c.state.hp, 11.0 if r > 8.0 else 10.0))


func test_quiet_night() -> void:
	_each_way(&"notte_quieta", &"cerusico", func(c: Combat) -> void:
		# Il Rattoppo lavora anche lui: si guarda solo ciò che ripara la carta.
		c.state.hp = 10.0
		var e := _still(c, 12.0)
		_advance(c, 2.0)
		near(c.repaired[&"notte_quieta"], 1.0, 0.0001)
		e.r = 7.9
		_advance(c, 1.0)
		near(c.repaired[&"notte_quieta"], 1.0, 0.0001)
		e.r = 12.0
		_advance(c, 30.0)
		near(c.repaired[&"notte_quieta"], 10.0, 0.0001))


func test_night_fishing() -> void:
	_each_way(&"pesca_notturna", &"pescatore", func(c: Combat) -> void:
		var usual: int = Db.enemy(&"naufrago").olio
		for i in 7:
			var before := c.state.oil
			_kill(c, _dummy(c, 8.3))
			eq(c.state.oil - before, usual + (1 if i in [2, 5] else 0), "morto %d" % (i + 1))
		var before := c.state.oil
		for i in 3:
			_kill(c, _dummy(c, 5.0))
		eq(c.state.oil - before, 3 * usual))


func test_running_steps() -> void:
	_each_way(&"passi_in_corsa", &"pescatore", func(c: Combat) -> void:
		for kind in [&"levriero", &"polena", &"falena", &"naufrago", &"granchio"]:
			near(c.attacks.vulnerability(_still(c, 5.0, kind)), 0.25 if kind in Attacks.RUNNERS else 0.0, 0.0001, kind))


# --- Il resto del gioco ---

func test_duels_ignore_him() -> void:
	eq(Db.nemesis_of(ME), &"")
	var s := RunState.new_run(5)
	s.char_order.assign([&"becchino", ME, &"veggente"])
	s.cards.append_array([&"sepolti_al_buio", &"sguardo_cieco", &"voci_lontane"] as Array[StringName])
	s.duel = Db.nemesis_of(&"becchino")
	var duel := Duel.create(s)
	for card in s.cards:
		eq(duel.attacks._synergy_on(card), false, card)
	eq(duel.attacks.is_lamp_off(), false)


## Il simulatore fa gli stessi conti in fretta: deve dare lo stesso combattimento.
func test_fast_combat_is_the_same() -> void:
	for team: Array in [[ME, &"guardiano", &"veggente"], [&"guardiano", ME, &"cerusico"], [&"veggente", ME, &"pescatore"], [ME, &"becchino", &"pescatore"]]:
		for bosses: Array in [[&"banco", &"palombaro", &"soffio"], [&"banco", &"relitto", &"soffio"]]:
			var results: Array = []
			for fast: bool in [false, true]:
				var s := RunState.new_run(11)
				s.char_order.assign(team)
				s.boss_order.assign(bosses)
				s.round = 10 if &"relitto" in bosses else 5
				for card in Db.ids(&"carte"):
					if Db.card(card).tipo == &"sincronia" and ME in Db.card(card).di and Db.card(card).di.all(
							func(hero: StringName) -> bool: return hero in team):
						s.cards.append(card)
				var c: Combat = FastController.FastCombat.new(s, RoundGen.generate(s)) if fast else Combat.new(s, RoundGen.generate(s))
				while not c.finished:
					c.step()
				results.append([c.tick, s.hp, s.growth, s.eyes, s.oil, c.repaired, c.won])
			eq(results[0], results[1], str(team))


# --- Aiuti ---

func _alone(mode := &"larga", cards: Array = []) -> Combat:
	return _with_team([ME, &"becchino", &"veggente"], mode, cards)


func _turn_off(c: Combat) -> void:
	c.attacks.obey({kind = &"spegni"})
	c.step()


## Uno fermo, del tipo voluto, che non muore e non è ancora stato colpito.
func _still(c: Combat, r: float, kind := &"naufrago") -> Enemy:
	var e := c.spawn(kind, 0.0, r)
	e.data = e.data.merged({velocita = 0.0, danno = 0}, true)
	e.max_hp = HUGE_HP
	e.hp = HUGE_HP
	e.bands_entered.assign(Bands.ALL)
	return e


## Una carta in coppia deve valere con ciascuno dei due in campo, e quando aiutano tutti e due.
func _each_way(card: StringName, partner: StringName, check: Callable) -> void:
	var third: StringName = HEROES.filter(func(hero: StringName) -> bool: return hero != partner)[0]
	for team: Array in [[ME, partner, third], [partner, ME, third], [third, partner, ME]]:
		var c := _with_team(team, &"larga", [card])
		c.attacks._attack_t = INF
		eq(c.state.synergy_on(card), true, "%s con %s in campo" % [card, team[0]])
		check.call(c)
