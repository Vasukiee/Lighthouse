extends TestCase
## Occhi e potenziamenti dell'eroe. I valori attesi sono quelli decisi per il gioco.

const ORDER: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
const TICK := Combat.TICK
const HUGE_HP := 1e6
## Con luce Larga, un punto fuori dalla fascia di ciascuno: lì niente bonus di fascia.
const AWAY := {&"becchino": 5.0, &"veggente": 3.0, &"guardiano": 3.0}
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
	for id: StringName in upgrades:
		for level in 4:
			var c := _combat(id)
			# Con un patto che aumenta il danno.
			c.state.cards.append(&"olio_nero")
			c.state.hero_upgrades[upgrades[id]] = level
			_dummy(c, AWAY[id])
			var bonus: float = Db.card(&"olio_nero").bonus_danno + Db.hero_upgrade(upgrades[id]).bonus_danno * level
			near(_hits(c, TICK)[0].amount, Db.character(id).danno * (1.0 + c.state.level_bonus() + bonus), 0.001,
					"%s livello %d" % [id, level])


func test_cap_holds() -> void:
	# Da solo sta sotto il limite, con Pala affilata no.
	var cap: float = Db.rules().limiti.moltiplicatore_colpo
	Db.override("personaggi.becchino.crescita.bonus_danno", cap - 1.1)
	var c := _combat(&"becchino")
	c.state.growth[&"becchino"] = 1.0
	c.state.hero_upgrades[&"pala_affilata"] = 3
	_dummy(c, 5.0)
	near(_hits(c, TICK)[0].amount, Db.character(&"becchino").danno * cap)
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
		_kill(c, c.spawn(&"naufrago", 0.0, 4.1))
		eq(c.state.growth[&"becchino"], 0.0, "lontano non è una morte utile")
		_kill(c, c.spawn(&"naufrago", 0.0, 4.0))
		var per_death: float = Db.character(&"becchino").crescita.per_morte \
				+ Db.hero_upgrade(&"anime_inquiete").per_morte * level
		near(c.state.growth[&"becchino"], per_death * Bands.strength(&"larga"), 0.0001, "livello %d" % level)


func test_pupilla_fissa() -> void:
	var hero := Db.character(&"veggente")
	for level in 4:
		for card: StringName in [&"", &"sguardo_lungo"]:
			var c := _combat(&"veggente")
			c.state.char_card = card
			c.state.hero_upgrades[&"pupilla_fissa"] = level
			_dummy(c, 4.0)
			var hits := _hits(c, 8.0)
			var start: float = hero.abilita.per_colpo if card == &"" else Db.card(card).per_colpo
			var per_hit: float = start + Db.hero_upgrade(&"pupilla_fissa").per_colpo * level
			var base := 1.0 + c.state.level_bonus()
			near(hits[1].amount, hero.danno * (base + per_hit), 0.001, "livello %d %s" % [level, card])
			near(hits[2].amount, hero.danno * (base + 2.0 * per_hit), 0.001)
			near(hits[-1].amount, hero.danno * (base + hero.abilita.bonus_max), 0.001, "il massimo non cambia")


## La quota che resta è scritta a mano, tetto compreso: con Terzo occhio il secondo livello darebbe 0,8 e il
## terzo 0,95. I valori sono fissati, così un bilanciamento dei dati non la cambia.
func test_memoria() -> void:
	Db.override("personaggi.veggente.abilita.bonus_max", 1.0)
	Db.override("potenziamenti_eroe.memoria.quota_mantenuta", 0.15)
	Db.override("potenziamenti_eroe.memoria.quota_max", 0.75)
	Db.override("carte.terzo_occhio.quota_mantenuta", 0.5)
	var hero := Db.character(&"veggente")
	var expected := {&"": [0.0, 0.15, 0.3, 0.45], &"terzo_occhio": [0.5, 0.65, 0.75, 0.75]}
	for card: StringName in expected:
		for level in 4:
			var c := _combat(&"veggente")
			c.state.char_card = card
			c.state.hero_upgrades[&"memoria"] = level
			var first := _dummy(c, 5.0)
			_hits(c, 8.0)
			near(c.attacks.focus_bonus(), 1.0)
			near(Abilities.focus_kept(c.state), expected[card][level], 0.001, "livello %d %s" % [level, card])
			_kill(c, first)
			_dummy(c, 4.0)
			near(_hits(c, 0.5)[0].amount, hero.danno * (1.0 + c.state.level_bonus() + expected[card][level]), 0.001,
					"livello %d %s" % [level, card])
	Db.reset()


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
	var hero := Db.character(&"guardiano")
	for level in 4:
		for count: int in [1, 2, 3]:
			var c := _combat(&"guardiano")
			c.state.hero_upgrades[&"fuoco_vivo"] = level
			for i in count:
				_dummy(c, 2.0 + 0.5 * i)
			for hit in _hits(c, TICK):
				var per_enemy: float = hero.abilita.per_nemico + Db.hero_upgrade(&"fuoco_vivo").per_nemico * level
				near(hit.amount, hero.danno * (1.0 + c.state.level_bonus() + per_enemy * (count - 1)), 0.001,
						"livello %d, %d in fila" % [level, count])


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
						Abilities.beam_targets(c.state), Abilities.blade_damage(c.state, 3),
						Abilities.beam_half_width_m(c.state), Abilities.hero_damage(c.state)],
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
	e.bands_entered.assign(Bands.ALL)
	return e


func _kill(c: Combat, e: Enemy) -> void:
	c.damage(e, 2.0 * HUGE_HP, c.state.active())


func _hits(c: Combat, seconds: float) -> Array[Dictionary]:
	c.events.clear()
	for i in roundi(seconds / TICK):
		c.step()
	return c.events.filter(func(event: Dictionary) -> bool: return event.type == &"hit")
