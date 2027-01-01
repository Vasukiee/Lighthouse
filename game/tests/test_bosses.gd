extends TestCase
## I valori attesi sono quelli della spec, sezioni 4 e 8. I personaggi sono spenti, salvo dove indicato.

const TICK := Combat.TICK
const HUGE_HP := 1e6
const ROUNDS: Array[int] = [5, 10, 15]
const HEALTH := {palombaro = [957.0, 1244.1, 1722.6], soffio = [810.0, 1053.0, 1458.0], banco = [660.0, 858.0, 1188.0]}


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
			near(boss.r, 14.0 - 0.6 * 10.05, 0.001, where)


func test_boss_damage() -> void:
	var expected := {palombaro = 21.0, soffio = 21.0, banco = 13.0}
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


# --- Il Palombaro ---

## Il colpo che lo porta a metà non toglie altro, per quanto sia forte. Poi è un nemico nuovo, al buio e da un altro lato.
func test_palombaro_comes_back() -> void:
	var data: Dictionary = Db.boss(&"palombaro").torna
	for amount: float in [500.0, 1e6]:
		var c := _combat(&"palombaro")
		_advance(c, 12.0)
		var boss := _boss(c)
		boss.marked = true
		boss.was_pushed = true
		boss.stun_t = 3.0
		var from := boss.angle
		c.events.clear()
		c.damage(boss, amount, &"becchino")
		near(boss.hp, boss.max_hp / 2.0)
		eq(_types(c), [&"hit", &"dive"])
		near(c.events[0].amount, boss.max_hp / 2.0)
		eq([boss.act, boss.r, boss.prev_r, boss.stun_t, boss.lit], [1, 11.0, 11.0, 0.0, false])
		eq([boss.bands_entered.is_empty(), boss.marked, boss.was_pushed], [true, false, false])
		var turned := rad_to_deg(fposmod(boss.angle - from, TAU))
		ok(turned >= data.lato_gradi[0] and turned <= data.lato_gradi[1], "girato di %.0f gradi" % turned)
		eq(c.enemies.size(), 1, "è sempre lui")
		_advance(c, 2.0)
		near(boss.r, 11.0 - 2.0 * 0.6 * 1.5, 0.001, "una volta e mezza più veloce")
		eq(_types(c).count(&"back"), 1, "si sente tornare una volta")
		c.damage(boss, 1e6, &"becchino")
		eq(c.enemies.size(), 0, "la seconda volta muore")


func test_palombaro_small_hits_make_him_leave_once() -> void:
	var c := _combat(&"palombaro")
	_advance(c, 12.0)
	var boss := _boss(c)
	for i in 12:
		c.damage(boss, boss.max_hp / 20.0, &"becchino")
	eq(_types(c).count(&"dive"), 1)
	near(boss.hp, boss.max_hp * 0.4, 0.001)


## Dove arrivano tutti da una parte sola torna da quella.
func test_palombaro_with_one_side_only() -> void:
	var night := 0
	for number in range(1, Nights.count() + 1):
		if Nights.rule(number, &"un_solo_lato") != null:
			night = number
	ok(night > 0, "c'è una notte così")
	var s := RunState.new_run(5, night)
	s.char_order.assign(Nights.teams(night)[0])
	var c := Combat.new(s, {bosses = [], groups = []})
	var boss := c.spawn(&"palombaro", 1.0, 4.0)
	c.damage(boss, 1e6, &"becchino")
	eq([boss.act, boss.angle], [1, 1.0])


# --- Il Soffio ---

## Il respiro comincia quando entra nella luce: 6 s, 3 con il fiato trattenuto, poi soffia per 4.
func test_soffio_breathes() -> void:
	var c := _combat(&"soffio")
	c.step()
	var boss := _boss(c)
	boss.stun_t = 1000.0
	_advance(c, 20.0)
	eq([boss.breath_t, c.light], [0.0, 6.0], "al buio non respira")
	boss.r = 5.9
	c.step()
	c.events.clear()
	var near_edge := _dummy(c, 5.0)
	var start := c.tick - 1
	for i in 720:
		c.step()
		var turn := (c.tick - start) % 180
		eq(boss.is_inhaling, turn >= 120, "trattiene, passo %d" % i)
		eq(boss.is_blowing, c.tick - start >= 180 and turn < 80, "soffia, passo %d" % i)
	eq(_types(c).filter(func(type: StringName) -> bool: return type in [&"inhale", &"blow"]),
			[&"inhale", &"blow", &"inhale", &"blow", &"inhale", &"blow", &"inhale", &"blow"])
	near(c.light, 4.0, 0.001)
	eq(near_edge.lit, false)
	near(c.state.light, 6.0, 0.001, "la luce scelta non cambia")


## Colpito abbastanza non soffia, e subisce di più fino al soffio dopo.
func test_soffio_broken_breath() -> void:
	var c := _inhaling()
	var boss := _boss(c)
	var usual := c.attacks.vulnerability(boss)
	near(boss.breath_need, 1.4 * c.attacks.plain_damage(3.0))
	c.damage(boss, boss.breath_need - 1.0, &"becchino")
	eq([boss.is_inhaling, _types(c).has(&"breath_broken")], [true, false], "non basta")
	c.damage(boss, 1.0, &"becchino")
	eq([boss.is_inhaling, boss.is_breathless, _types(c).count(&"breath_broken")], [false, true, 1])
	near(c.attacks.vulnerability(boss), usual + 0.4)
	_advance(c, 3.5)
	near(c.light, 6.0, 0.001, "niente soffio")
	eq(boss.is_breathless, true)
	# Al giro dopo nessuno lo ferma: soffia, e torna com'era.
	while not boss.is_blowing:
		c.step()
	c.step()
	near(c.light, 4.0)
	eq(boss.is_breathless, false)


## La Fossa sotto di lui lo ferma sempre, per quanto fiato gli resti. Fuori da quel momento non cambia niente.
func test_soffio_and_the_fossa() -> void:
	var c := _inhaling()
	var boss := _boss(c)
	boss.breath_left = 1e6
	c.attackers_enabled = true
	var at := Vector2.from_angle(boss.angle) * boss.r
	c.attacks.obey({kind = &"fossa", x = at.x, y = at.y})
	c.step()
	eq(_types(c).filter(func(type: StringName) -> bool: return type in [&"fossa", &"breath_broken"]), [&"breath_broken", &"fossa"])
	eq([boss.is_inhaling, boss.is_breathless], [false, true])
	c.events.clear()
	BossMoves.break_breath(c, boss)
	eq(c.events.size(), 0, "non lo sta più trattenendo")


## "Abbastanza" cresce con ciò che è dell'eroe, non con ciò che si compra per il faro.
func test_what_is_enough_depends_on_the_hero() -> void:
	var c := _inhaling()
	var plain := c.attacks.plain_damage(3.0)
	c.state.upgrades[&"lente"] = 3
	c.state.cards.append(&"olio_nero")
	near(c.attacks.plain_damage(3.0), plain, 0.001, "né il faro né le carte")
	c.state.growth[c.state.active()] = 1.0
	ok(c.attacks.plain_damage(3.0) > plain, "la sua barra sì")
	for id in Db.ids(&"personaggi"):
		c.state.char_order[0] = id
		ok(c.attacks.plain_damage(3.0) > 0.0, id)


func test_soffio_light_minimum() -> void:
	var c := _inhaling(&"stretta")
	near(c.light, 4.0, 0.001, "prima")
	_advance(c, 3.1)
	near(c.light, 3.0)


func test_soffio_adds_to_falene() -> void:
	# Il limite di 2 m riguarda solo le Falene.
	var c := _inhaling(&"larga")
	c.state.upgrades[&"lente"] = 5
	for i in 5:
		_dummy(c, 2.0, &"falena")
	_advance(c, 1.0)
	near(c.light, 8.0, 0.001, "solo falene")
	_advance(c, 2.1)
	near(c.light, 6.0, 0.001, "falene e soffio")


func test_soffio_death_restores_light() -> void:
	var c := _inhaling()
	_dummy(c, 14.0)
	_advance(c, 3.1)
	near(c.light, 4.0)
	c.damage(_boss(c), 1e6, &"becchino")
	c.step()
	near(c.light, 6.0)
	_advance(c, 9.0)
	near(c.light, 6.0, 0.001, "nemmeno al ciclo dopo")


# --- Il Banco ---

## Uno, due, quattro: la salute in tutto non cambia, i colpi sono sempre più deboli, e ogni pezzo libera una larva.
func test_banco_divides() -> void:
	for number in ROUNDS:
		var c := _combat(&"banco", number)
		_advance(c, 12.0)
		var whole := _boss(c)
		var health := whole.max_hp
		var from := whole.angle
		whole.marked = true
		c.events.clear()
		c.damage(whole, health / 2.0, &"becchino")
		var parts := _bosses(c)
		eq([parts.size(), _larvae(c).size(), _types(c).count(&"divide")], [2, 2, 1])
		for i in 2:
			eq([parts[i].act, parts[i].family, parts[i].marked, parts[i].entered], [1, whole.uid, true, whole.entered])
			near(parts[i].hp, health / 4.0)
			near(parts[i].max_hp, health / 4.0)
			near(parts[i].strength, 0.6)
			near(absf(rad_to_deg(angle_difference(from, parts[i].angle))), 60.0, 0.01)
			near(parts[i].r, whole.r)
		for part: Enemy in parts:
			c.damage(part, part.hp / 2.0, &"becchino")
		parts = _bosses(c)
		eq([parts.size(), _larvae(c).size()], [4, 6])
		var left := 0.0
		for part: Enemy in parts:
			eq(part.act, 2)
			near(part.strength, 0.36)
			left += part.hp
		near(left, health / 4.0)
		c.damage(parts[0], parts[0].hp * 0.6, &"becchino")
		eq(_bosses(c).size(), 4, "più di così non si divide")


## Un colpo che lo uccide lo uccide: non si divide da morto.
func test_banco_one_huge_hit() -> void:
	var c := _combat(&"banco")
	c.step()
	c.damage(_boss(c), 1e6, &"becchino")
	eq(c.enemies.size(), 0)


## I pezzi contano come un boss solo: olio, Occhi e uccisione con l'ultimo, e il round aspetta tutti.
func test_banco_counts_as_one() -> void:
	var c := _combat(&"banco")
	c.step()
	var before := [c.state.oil, c.state.eyes]
	c.damage(_boss(c), _boss(c).max_hp / 2.0, &"becchino")
	for larva in _larvae(c):
		c.damage(larva, 1e6, &"becchino")
	var oil := c.state.oil
	var parts := _bosses(c)
	c.damage(parts[0], 1e6, &"becchino")
	eq([c.state.oil, c.state.eyes], [oil, before[1]], "manca l'altro")
	eq((c.tally.get(&"banco", {}) as Dictionary).get("kills", 0), 0)
	c.step()
	eq(c.finished, false)
	c.damage(parts[1], 1e6, &"becchino")
	eq([c.state.oil - oil, c.state.eyes - before[1]], [30, 10])
	eq(c.tally[&"banco"].kills, 1)
	c.step()
	ok(c.finished and c.won)


func test_banco_pieces_hit_less() -> void:
	var c := _combat(&"banco")
	c.step()
	c.damage(_boss(c), _boss(c).max_hp / 2.0, &"becchino")
	for larva in _larvae(c):
		c.damage(larva, 1e6, &"becchino")
	for part: Enemy in _bosses(c):
		part.r = 0.5
	var before := c.state.hp
	c.step()
	near(before - c.state.hp, 2.0 * 13.0 * 0.6, 0.001)


# --- Tutti ---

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


func _bosses(c: Combat) -> Array[Enemy]:
	return c.enemies.filter(func(e: Enemy) -> bool: return e.is_boss)


func _types(c: Combat) -> Array:
	return c.events.map(func(event: Dictionary) -> StringName: return event.type)


## Il Soffio nella luce, fermo, che ha appena cominciato a trattenere il fiato.
func _inhaling(mode := &"media") -> Combat:
	var c := _combat(&"soffio")
	c.state.light_mode = mode
	c.step()
	var boss := _boss(c)
	boss.stun_t = 1000.0
	boss.r = 2.5
	while not boss.is_inhaling:
		c.step()
	c.events.clear()
	return c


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
