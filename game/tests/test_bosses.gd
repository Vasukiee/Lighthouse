extends TestCase
## I valori attesi sono quelli decisi per il gioco. I personaggi sono spenti, salvo dove indicato.

const TICK := Combat.TICK
const HUGE_HP := 1e6
const ROUNDS: Array[int] = [5, 10, 15]
const HEALTH := {palombaro = [580.0, 725.0, 986.0], soffio = [540.0, 675.0, 918.0], banco = [400.0, 500.0, 680.0]}


func test_boss_values() -> void:
	for id: StringName in [&"palombaro", &"soffio", &"banco"]:
		for number in ROUNDS:
			var where := "%s, round %d" % [id, number]
			var health: float = HEALTH[id][ROUNDS.find(number)]
			var c := _combat(id, number)
			c.step()
			var boss := c.enemies[0]
			eq(boss.kind, id, "comparsa a t=0, " + where)
			near(boss.hp, health, 0.001, where)
			near(boss.max_hp, health, 0.001, where)
			_advance(c, 10.0)
			near(boss.r, 14.0 - 0.8 * 10.05, 0.001, where)


func test_boss_damage() -> void:
	var expected := {palombaro = 26.0, soffio = 26.0, banco = 16.0}
	for id: StringName in expected:
		var c := _combat(id)
		c.step()
		c.enemies[0].r = 0.5
		var times: Array[float] = []
		for i in roundi(7.0 / TICK):
			var before := c.state.hp
			c.step()
			if c.state.hp < before:
				near(before - c.state.hp, expected[id], 0.001, id)
				times.append(c.t)
		eq(times.size(), 4, id)
		for i in range(1, times.size()):
			near(times[i] - times[i - 1], 2.0, 0.001, "%s, colpo %d" % [id, i])


func test_soffio_shortens_light() -> void:
	var c := _combat(&"soffio")
	var near_edge := _dummy(c, 5.0)
	# Il passo i comincia a i * 0.05 s: 160 passi sono 8 s, 80 sono 4 s.
	for i in 560:
		c.step()
		var short := i >= 160 and i % 160 < 80
		near(c.light, 4.0 if short else 6.0, 0.001, "a %.2f s" % (i * TICK))
		eq(near_edge.lit, not short, "nemico a 5 m, a %.2f s" % (i * TICK))
	near(c.state.light, 6.0, 0.001, "la luce scelta non cambia")


func test_soffio_light_minimum() -> void:
	var c := _combat(&"soffio")
	c.state.light_mode = &"stretta"
	_advance(c, 8.0)
	near(c.light, 4.0, 0.001, "prima")
	_advance(c, 1.0)
	near(c.light, 3.0)


func test_soffio_adds_to_falene() -> void:
	# Il limite di 2 m riguarda solo le Falene.
	var c := _combat(&"soffio")
	c.state.light_mode = &"larga"
	c.state.upgrades[&"lente"] = 5
	for i in 5:
		_dummy(c, 2.0, &"falena")
	_advance(c, 8.0)
	near(c.light, 8.0, 0.001, "solo falene")
	_advance(c, 1.0)
	near(c.light, 6.0, 0.001, "falene e soffio")


func test_soffio_death_restores_light() -> void:
	var c := _combat(&"soffio")
	_dummy(c, 14.0)
	_advance(c, 9.0)
	near(c.light, 4.0)
	c.damage(_boss(c), 1000.0, &"becchino")
	c.step()
	near(c.light, 6.0)
	_advance(c, 8.0)
	near(c.light, 6.0, 0.001, "nemmeno al ciclo dopo")


func test_banco_releases_larvae() -> void:
	for number in ROUNDS:
		var c := _combat(&"banco", number)
		c.step()
		var boss := _boss(c)
		boss.r = 8.0
		var one_percent := boss.max_hp / 100.0
		var released := 0
		for percent in range(99, 0, -1):
			c.damage(boss, one_percent, &"becchino")
			if percent in [80, 60, 40, 20]:
				released += 3
			eq(_larvae(c).size(), released, "round %d, salute %d%%" % [number, percent])
		c.damage(boss, 1000.0, &"becchino")
		eq(_larvae(c).size(), 12, "morendo non ne libera altre")
		for larva in _larvae(c):
			near(larva.max_hp, 10.0 * (1.0 + 0.09 * (number - 1)))
			near(larva.r, 8.0, 0.4)
			near(larva.angle, boss.angle, 0.2)


func test_banco_one_hit_many_thresholds() -> void:
	# Percentuale tolta con un colpo solo → larve dovute.
	var expected := {19: 0, 20: 3, 45: 6, 79: 9, 80: 12, 100: 12, 300: 12}
	for percent: int in expected:
		var c := _combat(&"banco")
		c.step()
		c.damage(_boss(c), 4.0 * percent, &"becchino")
		eq(_larvae(c).size(), expected[percent], "colpo da %d%%" % percent)


func test_banco_round_waits_for_larvae() -> void:
	var c := _combat(&"banco")
	c.step()
	c.damage(_boss(c), 1000.0, &"becchino")
	c.step()
	eq(c.finished, false)
	for larva in _larvae(c):
		c.damage(larva, 1000.0, &"becchino")
	c.step()
	ok(c.finished and c.won)


func test_same_result_with_bosses() -> void:
	for id: StringName in [&"palombaro", &"soffio", &"banco"]:
		var results: Array[Dictionary] = []
		for record: bool in [true, false]:
			var s := _state(10)
			s.boss_order[1] = id
			s.hp = HUGE_HP
			var c := Combat.new(s, RoundGen.generate(s))
			c.record_events = record
			while not c.finished:
				c.step()
			ok(c.won, "%s: round perso" % id)
			results.append({t = c.t, state = s.to_dict()})
		ok(results[0] == results[1], "%s: esiti diversi" % id)


## Un combattimento con il solo boss, che compare al primo passo. Personaggi spenti, e il faro non può cadere.
func _combat(boss: StringName, number := 5) -> Combat:
	var nobody: Array[StringName] = []
	var c := Combat.new(_state(number), {bosses = [boss], groups = [{side = 1.0, enemies = nobody}]})
	c.attackers_enabled = false
	c.state.hp = HUGE_HP
	return c


func _state(number: int) -> RunState:
	var s := RunState.new_run(5)
	s.char_order.assign([&"becchino", &"veggente", &"guardiano"])
	s.round = number
	# Le distanze di questi test sono pensate per una luce a 6 m.
	s.light_mode = &"media"
	return s


func _boss(c: Combat) -> Enemy:
	return c.enemies.filter(func(e: Enemy) -> bool: return e.is_boss)[0]


func _larvae(c: Combat) -> Array[Enemy]:
	return c.enemies.filter(func(e: Enemy) -> bool: return e.kind == &"larva")


## Un nemico fermo.
func _dummy(c: Combat, r: float, kind := &"naufrago") -> Enemy:
	var e := c.spawn(kind, 0.0, r)
	e.stun_t = 1000.0
	return e


func _advance(c: Combat, seconds: float) -> void:
	for i in roundi(seconds / TICK):
		c.step()
