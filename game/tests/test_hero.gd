extends TestCase
## Occhi e potenziamenti dell'eroe. I valori attesi sono quelli della spec, sezione 6,
## e per prezzi e rimborso quelli della spec della 0.4.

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
		&"rematore": 0, &"calafato": 2, &"palombaro": 10, &"soffio": 10, &"banco": 10, &"nenia": 10, &"relitto": 10,
	}
	eq(expected.keys(), Db.ids(&"nemici") + Db.ids(&"boss"))
	eq(_state(&"becchino").eyes, 0)
	for debt: int in [0, 3]:
		for source in ORDER:
			for kind: StringName in expected:
				var c := _combat(source)
				c.state.debt_rounds = debt
				var e := c.spawn(kind, 0.0, 10.0)
				# La prima volta il Palombaro non muore: torna.
				e.act = 1
				c.damage(e, 1e5, source)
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
			eq(costs, [20, 50, 90, -1], upgrade)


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
	# Le Visioni salgono mentre si misura.
	Db.override("personaggi.veggente.crescita.bonus_danno", 0.0)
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
		c.state.eyes = 19
		eq(c.buy(&"pala_affilata", 0), false, "Occhi insufficienti")
		c.state.eyes = 20
		eq(c.buy(&"pala_affilata", 1), false, "livello diverso da quello mostrato")
		eq(c.buy(&"sguardo_ardente", 0), false, "di un altro personaggio")
		eq(c.buy(&"pala_affilata", 0), true, "Occhi esatti")
		eq(c.buy(&"pala_affilata", 0), false, "un doppio tocco vale una volta")
		eq([c.state.eyes, c.state.oil, c.state.hero_upgrades[&"pala_affilata"]], [0, oil, 1])
		eq(c.state.stats.upgrades_bought, [&"pala_affilata"])
		c.state.eyes = 500
		for level: int in [1, 2]:
			eq(c.buy(&"pala_affilata", level), true)
		eq(c.state.eyes, 360)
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


## Quando l'eroe esce perde i livelli e tutti gli Occhi spesi tornano, sommati a quelli conservati. Le barre restano.
func test_refund_when_the_hero_leaves() -> void:
	# Livelli da comprare per ciascuno dei suoi tre potenziamenti → Occhi che tornano.
	var cases := {[0, 0, 0]: 0, [1, 0, 0]: 20, [0, 3, 0]: 160, [2, 1, 1]: 110, [3, 3, 3]: 480}
	for number: int in [4, 5, 9, 10]:
		for levels: Array in cases:
			var label := "round %d, %s" % [number, levels]
			var c := _in_prep(number)
			var id := c.state.active()
			c.state.growth[id] = 0.4
			c.state.eyes = 500
			_buy_levels(c, levels)
			eq(c.state.eyes, 500 - cases[levels], label)
			_win(c)
			var leaves := number % 5 == 0
			eq(c.state.eyes, 500 if leaves else 500 - cases[levels], label)
			eq(c.state.eyes_back, cases[levels] if leaves else 0, label)
			ok(c.state.growth[id] >= 0.4, "la barra resta")
			if not leaves:
				eq(Db.hero_upgrades_of(id).map(func(up: StringName) -> int: return c.state.hero_upgrades[up]), levels, label)
				continue
			eq(c.state.hero_upgrades.values().max(), 0, label + ": chi entra parte da zero")
			c.choose_card(c.state.offered[0])
			eq(c.state.eyes, 500, label + ": la carta non cambia gli Occhi")
			eq(c.buy(Db.hero_upgrades_of(c.state.active())[0], 0), true, "e si spendono per chi entra")
	var c := _in_prep(15)
	c.state.eyes = 57
	c.start(2)
	eq([c.state.eyes, c.state.hero_upgrades.values().max()], [0, 0], "una partita nuova riparte da zero")


## Il secondo cambio rende solo ciò che ha speso il secondo eroe, anche comprato combattendo.
func test_each_hero_gives_back_only_its_own() -> void:
	var c := _in_prep(5)
	c.state.eyes = 100
	_buy_levels(c, [2, 0, 0])
	_win(c)
	eq([c.state.eyes, c.state.eyes_back], [100, 70])
	c.choose_card(c.state.offered[0])
	c.state.round = 10
	eq(c.buy(&"memoria", 0), true)
	c.ignite()
	eq(c.buy(&"sguardo_ardente", 0), true)
	c.combat.finished = true
	c.combat.won = true
	c.finish_combat()
	eq([c.state.round, c.state.eyes, c.state.eyes_back], [11, 100, 40])


## Dopo l'ultimo round, o se si perde, non entra nessuno e non torna nulla.
func test_no_refund_when_the_run_ends() -> void:
	for won: bool in [true, false]:
		var c := _in_prep(15 if won else 5)
		c.state.eyes = 100
		_buy_levels(c, [1, 0, 0])
		_win(c, won)
		eq([c.state.phase, c.state.eyes, c.state.eyes_back], [&"won" if won else &"lost", 80, 0])


## Chiusa l'app alla scelta della carta, gli Occhi tornati sono gli stessi e non tornano due volte.
func test_refund_survives_a_restart() -> void:
	for number: int in [5, 10]:
		var store := SaveStore.new(temp_dir())
		var c := _in_prep(number, store)
		c.state.eyes = 80
		_buy_levels(c, [2, 0, 0])
		_win(c)
		for i in 3:
			c = RunController.new(SaveStore.new(temp_dir()))
			eq(c.resume(), true)
			eq([c.state.phase, c.state.eyes, c.state.eyes_back], [&"card", 80, 70], "ripresa %d" % i)
		c.choose_card(c.state.offered[0])
		c = RunController.new(SaveStore.new(temp_dir()))
		c.resume()
		eq([c.state.phase, c.state.eyes], [&"prep", 80])


## Un combattimento vuoto con `id` attivo, nel primo round del suo blocco.
func _combat(id: StringName) -> Combat:
	var s := _state(id)
	s.hp = HUGE_HP
	return Combat.new(s, {groups = [], bosses = []})


func _state(id: StringName) -> RunState:
	var s := RunState.new_run(5)
	s.char_order = ORDER.duplicate()
	s.round = ROUNDS[id]
	return s


func _in_prep(number: int, store: SaveStore = null) -> RunController:
	var c := RunController.new(store)
	c.start(4)
	c.choose_order(ORDER)
	c.choose_card(c.state.offered[0])
	c.state.char_card = &""
	c.state.round = number
	return c


## Compra per chi è attivo tanti livelli di ciascuno dei suoi tre potenziamenti.
func _buy_levels(c: RunController, levels: Array) -> void:
	for i in 3:
		for level: int in levels[i]:
			eq(c.buy(Db.hero_upgrades_of(c.state.active())[i], level), true)


func _win(c: RunController, won := true) -> void:
	c.ignite()
	c.combat.finished = true
	c.combat.won = won
	c.finish_combat()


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
