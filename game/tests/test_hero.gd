extends TestCase
## Occhi e potenziamenti dell'eroe. I valori attesi sono quelli decisi per il gioco.

const ORDER: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
const TICK := Combat.TICK
const HUGE_HP := 1e6
## Il primo round in cui ciascuno è attivo.
const ROUNDS := {&"becchino": 1, &"veggente": 6, &"guardiano": 11}


## Chiunque uccida, e anche con Debito.
func test_eyes_for_every_creature() -> void:
	var expected := {
		&"naufrago": 1, &"levriero": 1, &"grappolo": 2, &"larva": 0, &"polena": 2, &"granchio": 3, &"falena": 2,
		&"palombaro": 10, &"soffio": 10, &"banco": 10,
	}
	eq(expected.keys(), Db.ids(&"nemici") + Db.ids(&"boss"))
	eq(_state(&"becchino").eyes, 0)
	for debt: int in [0, 3]:
		for source in ORDER:
			for kind: StringName in expected:
				var c := _combat(source)
				c.state.debt_rounds = debt
				c.damage(c.spawn(kind, 0.0, 10.0), 1e5, source)
				eq(c.state.eyes, expected[kind], "%s ucciso da %s, debito %d" % [kind, source, debt])


func test_ids_and_costs() -> void:
	eq(Db.hero_upgrades_of(&"becchino"), [&"pala_affilata", &"fossa_profonda", &"anime_inquiete"])
	eq(Db.hero_upgrades_of(&"veggente"), [&"sguardo_ardente", &"pupilla_fissa", &"memoria"])
	eq(Db.hero_upgrades_of(&"guardiano"), [&"lampada_rovente", &"raggio_lungo", &"fuoco_vivo"])
	for id in ORDER:
		var s := _state(id)
		for upgrade in Db.hero_upgrades_of(id):
			var costs: Array[int] = []
			for level in 4:
				s.hero_upgrades[upgrade] = level
				costs.append(s.upgrade_cost(upgrade))
			eq(costs, [35, 65, 100, -1], upgrade)


## Il primo colpo a ogni livello: il bonus si somma agli altri.
func test_damage_of_each_hero() -> void:
	var upgrades := {&"becchino": &"pala_affilata", &"veggente": &"sguardo_ardente", &"guardiano": &"lampada_rovente"}
	var per_level := {&"becchino": 0.25, &"veggente": 0.2, &"guardiano": 0.15}
	for id: StringName in upgrades:
		for level in 4:
			var c := _combat(id)
			# Senza Fuoco stretto e con un patto che aumenta il danno.
			c.state.light = 10.0
			c.state.cards.append(&"olio_nero")
			c.state.hero_upgrades[upgrades[id]] = level
			_dummy(c, 4.0)
			near(_hits(c, TICK)[0].amount, Db.character(id).danno * (1.5 + c.state.level_bonus() + per_level[id] * level),
					0.001, "%s livello %d" % [id, level])


func test_cap_holds() -> void:
	Db.override("personaggi.becchino.crescita.bonus_danno", 1.9)
	var c := _combat(&"becchino")
	c.state.growth[&"becchino"] = 1.0
	c.state.hero_upgrades[&"pala_affilata"] = 3
	_dummy(c, 4.0)
	near(_hits(c, TICK)[0].amount, 30.0 * 3.0, 0.001, "non 3,65")
	Db.reset()


func test_fossa_profonda() -> void:
	for level in 4:
		for card: StringName in [&"", &"fossa_comune"]:
			var c := _combat(&"becchino")
			c.state.char_card = card
			c.state.hero_upgrades[&"fossa_profonda"] = level
			var boss := _dummy(c, 2.0, &"palombaro")
			var others: Array[Enemy] = []
			for i in 10:
				others.append(_dummy(c, 3.0 + 0.1 * i))
			for e: Enemy in [boss] + others:
				e.stun_t = 0.0
			c.step()
			var label := "livello %d %s" % [level, card]
			near(boss.stun_t, 2.0, 0.001, label + ": i boss come prima")
			var stunned := others.filter(func(e: Enemy) -> bool: return e.stun_t > 0.0)
			eq(stunned.size(), (3 if card == &"" else 6) + level - 1, label)
			near(others[0].stun_t, (3.0 if card == &"" else 4.0) + 0.5 * level, 0.001, label)


func test_anime_inquiete() -> void:
	for level in 4:
		var c := _combat(&"becchino")
		c.state.hero_upgrades[&"anime_inquiete"] = level
		_kill(c, c.spawn(&"naufrago", 0.0, 5.1))
		eq(c.state.growth[&"becchino"], 0.0, "lontano non è una morte utile")
		_kill(c, c.spawn(&"naufrago", 0.0, 5.0))
		near(c.state.growth[&"becchino"], 0.02 + 0.01 * level, 0.0001, "livello %d" % level)


func test_pupilla_fissa() -> void:
	for level in 4:
		for card: StringName in [&"", &"sguardo_lungo"]:
			var c := _combat(&"veggente")
			c.state.char_card = card
			c.state.hero_upgrades[&"pupilla_fissa"] = level
			_dummy(c, 4.0)
			var hits := _hits(c, 8.0)
			var per_hit := (0.1 if card == &"" else 0.2) + 0.03 * level
			var base := 1.0 + c.state.level_bonus()
			near(hits[1].amount, 22.0 * (base + per_hit), 0.001, "livello %d %s" % [level, card])
			near(hits[2].amount, 22.0 * (base + 2.0 * per_hit), 0.001)
			near(hits[-1].amount, 22.0 * (base + 1.0), 0.001, "il massimo non cambia")


func test_memoria() -> void:
	var kept := {&"": [0.0, 0.15, 0.3, 0.45], &"terzo_occhio": [0.5, 0.65, 0.75, 0.75]}
	for card: StringName in kept:
		for level in 4:
			var c := _combat(&"veggente")
			c.state.char_card = card
			c.state.hero_upgrades[&"memoria"] = level
			var first := _dummy(c, 5.0)
			_hits(c, 8.0)
			near(c.attacks.focus_bonus(), 1.0)
			_kill(c, first)
			_dummy(c, 4.0)
			near(_hits(c, 0.5)[0].amount, 22.0 * (1.0 + c.state.level_bonus() + kept[card][level]), 0.001,
					"livello %d %s" % [level, card])


func test_raggio_lungo() -> void:
	for level in 4:
		for card: StringName in [&"", &"cristallo"]:
			var c := _combat(&"guardiano")
			c.state.char_card = card
			c.state.hero_upgrades[&"raggio_lungo"] = level
			for i in 11:
				_dummy(c, 2.0 + 0.2 * i)
			eq(_hits(c, TICK).size(), 3 + level + (0 if card == &"" else 3), "livello %d %s" % [level, card])


func test_fuoco_vivo() -> void:
	for level in 4:
		for case: Array in [[&"", 4.0, 0.6 + 0.1 * level], [&"", 7.0, 0.3 + 0.05 * level], [&"", 10.0, 0.0],
				[&"stoppino_corto", 3.0, 0.8 + 0.1 * level], [&"stoppino_corto", 6.5, 0.4 + 0.05 * level]]:
			var c := _combat(&"guardiano")
			c.state.char_card = case[0]
			c.state.light = case[1]
			c.state.hero_upgrades[&"fuoco_vivo"] = level
			_dummy(c, 2.0)
			near(_hits(c, TICK)[0].amount, 15.0 * (1.0 + c.state.level_bonus() + case[2]), 0.001,
					"livello %d %s luce %s" % [level, case[0], case[1]])


## Anche con livelli altrui scritti nello stato, in supporto non cambia nulla: né i valori né i colpi.
func test_nothing_in_support() -> void:
	for id in ORDER:
		var results: Array[Dictionary] = []
		for level: int in [0, 3]:
			var c := _combat(id)
			for other: StringName in Db.ids(&"potenziamenti_eroe"):
				if Db.hero_upgrade(other).eroe != id:
					c.state.hero_upgrades[other] = level
			for i in 5:
				_dummy(c, 2.0 + 0.5 * i).hp = 200.0
			c.enemies[0].stun_t = 0.0
			var hits := _hits(c, 15.0)
			results.append({
				hits = hits, growth = c.state.growth,
				values = [Abilities.fossa_targets(c.state), Abilities.fossa_duration_s(c.state, false),
						Abilities.anime_per_death(c.state), Abilities.focus_per_hit(c.state), Abilities.focus_kept(c.state),
						Abilities.beam_targets(c.state), Abilities.narrow_light_damage(c.state), Abilities.hero_damage(c.state)],
			})
		eq(results[0], results[1], id)


func test_buy_rules() -> void:
	for fighting: bool in [false, true]:
		var c := _in_prep(1)
		if fighting:
			c.ignite()
		var oil := c.state.oil
		c.state.eyes = 34
		eq(c.buy(&"pala_affilata", 0), false, "Occhi insufficienti")
		c.state.eyes = 35
		eq(c.buy(&"pala_affilata", 1), false, "livello diverso da quello mostrato")
		eq(c.buy(&"sguardo_ardente", 0), false, "di un altro personaggio")
		eq(c.buy(&"pala_affilata", 0), true, "Occhi esatti")
		eq(c.buy(&"pala_affilata", 0), false, "un doppio tocco vale una volta")
		eq([c.state.eyes, c.state.oil, c.state.hero_upgrades[&"pala_affilata"]], [0, oil, 1])
		eq(c.state.stats.upgrades_bought, [&"pala_affilata"])
		c.state.eyes = 500
		for level: int in [1, 2]:
			eq(c.buy(&"pala_affilata", level), true)
		eq(c.state.eyes, 335)
		eq(c.buy(&"pala_affilata", 3), false, "livello massimo")
		if fighting:
			c.combat.finished = true
			eq(c.buy(&"fossa_profonda", 0), false, "a combattimento finito")
	var c := RunController.new()
	c.start(1)
	c.state.eyes = 500
	for phase: String in ["ordine", "carta"]:
		for id in Db.ids(&"potenziamenti_eroe"):
			eq(c.buy(id, 0), false, phase)
		c.choose_order(ORDER)


## Quando esce si perdono i livelli; restano gli Occhi e le barre.
func test_lost_when_the_hero_leaves() -> void:
	for number: int in [4, 5, 9, 10]:
		var c := _in_prep(number)
		var id := c.state.active()
		c.state.growth[id] = 0.4
		c.state.eyes = 87
		var upgrade := Db.hero_upgrades_of(id)[0]
		c.buy(upgrade, 0)
		c.ignite()
		c.combat.finished = true
		c.combat.won = true
		c.finish_combat()
		var leaves := number % 5 == 0
		eq(c.state.hero_upgrades[upgrade], 0 if leaves else 1, "round %d" % number)
		eq(c.state.eyes, 52)
		ok(c.state.growth[id] >= 0.4, "la barra resta")
		if leaves:
			eq(c.state.hero_upgrades.values().max(), 0)
			c.choose_card(c.state.offered[0])
			eq(c.state.eyes, 52, "e si spendono per chi entra")
			eq(c.buy(Db.hero_upgrades_of(c.state.active())[0], 0), true)
	var c := _in_prep(15)
	c.state.eyes = 57
	c.start(2)
	eq([c.state.eyes, c.state.hero_upgrades.values().max()], [0, 0], "una partita nuova riparte da zero")


## Un combattimento vuoto con `id` attivo, nel primo round del suo blocco.
func _combat(id: StringName) -> Combat:
	var s := _state(id)
	s.hp = HUGE_HP
	return Combat.new(s, {groups = [], boss = &""})


func _state(id: StringName) -> RunState:
	var s := RunState.new_run(5)
	s.char_order = ORDER.duplicate()
	s.round = ROUNDS[id]
	return s


func _in_prep(number: int) -> RunController:
	var c := RunController.new()
	c.start(4)
	c.choose_order(ORDER)
	c.choose_card(c.state.offered[0])
	c.state.char_card = &""
	c.state.round = number
	return c


## Un nemico fermo che non muore.
func _dummy(c: Combat, r: float, kind := &"naufrago") -> Enemy:
	var e := c.spawn(kind, 0.0, r)
	e.hp = HUGE_HP
	e.stun_t = 1000.0
	return e


func _kill(c: Combat, e: Enemy) -> void:
	c.damage(e, 2.0 * HUGE_HP, c.state.active())


func _hits(c: Combat, seconds: float) -> Array[Dictionary]:
	c.events.clear()
	for i in roundi(seconds / TICK):
		c.step()
	return c.events.filter(func(event: Dictionary) -> bool: return event.type == &"hit")
