extends TestCase
## Ciò che il simulatore misura durante una partita, oltre all'esito.

const Simulate := preload("res://sim/simulate.gd")
const ORDER: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
const BOSSES: Array[StringName] = [&"soffio", &"banco", &"palombaro"]


## Compare chi è nel round estratto; le larve quando qualcuno si divide.
func test_creatures_of_every_round() -> void:
	Db.override("regole.faro.salute", 100000)
	var record: Dictionary = Simulate.play(RunController.new(), 5, ORDER, BOSSES, BotReasoned.new())
	var c := RunController.new()
	c.start(5)
	c.state.boss_order = BOSSES
	eq(record.round, 15)
	eq(record.appeared.keys(), Bestiary.ids())
	eq(record.seen.keys(), Bestiary.ids())
	for number in range(1, 16):
		c.state.round = number
		var expected := {}
		var drawn := RoundGen.generate(c.state)
		for group: Dictionary in drawn.groups:
			for id: StringName in group.enemies:
				expected[id] = true
		for boss: StringName in drawn.bosses:
			expected[boss] = true
		if &"grappolo" in expected or &"banco" in expected:
			expected[&"larva"] = true
		for id in Bestiary.ids():
			eq(number in record.appeared[id], id in expected, "round %d, %s" % [number, id])
	for id: StringName in record.seen:
		ok(record.seen[id].all(func(number: int) -> bool: return number in record.appeared[id]), id)
	Db.reset()


## Il round in cui si perde conta: chi è comparso senza entrare nella luce è comparso, non scoperto.
func test_creatures_of_the_lost_round() -> void:
	Db.override("regole.marea.inizio_s", 0)
	Db.override("regole.marea.danno_s", 1000)
	var record: Dictionary = Simulate.play(RunController.new(), 5, ORDER, BOSSES, BotReasoned.new())
	Db.reset()
	eq([record.won, record.round], [false, 1])
	eq(record.appeared[&"naufrago"], [1])
	eq(record.seen[&"naufrago"], [])
	eq(record.appeared[&"falena"], [], "chi non compare ha comunque la sua voce")
	eq(record.hits, [[0, 0]])


## [bonus, di cui già al tetto]: il tetto è 3 volte, cioè +200%.
func test_hits_at_the_cap() -> void:
	var measures := SimMeasures.new()
	for number: int in [3, 5, 11]:
		var c := _fight(number)
		measures.begin(c.combat)
		for bonus: float in [0.0, 1.9, 2.0, 2.5]:
			near(c.combat.attacks.multiplier(bonus), minf(3.0, 1.0 + bonus))
		measures.end(c.combat)
	eq(measures.hits, [[8, 4], [0, 0], [4, 2]])


## Conta solo chi ha l'ultimo livello nell'ultimo blocco: danno con quel livello e senza.
func test_last_damage_level() -> void:
	for case: Array in [
		# [round, livello della Lampada rovente, bonus dei colpi, atteso]
		[11, 3, [1.0], [2.0, 1.85]], [15, 3, [2.5], [3.0, 3.0]], [12, 3, [2.05, 1.0], [5.0, 4.75]],
		[11, 2, [1.0], [0.0, 0.0]],
	]:
		var measures := SimMeasures.new()
		var c := _fight(case[0])
		c.state.hero_upgrades[&"lampada_rovente"] = case[1]
		measures.begin(c.combat)
		for bonus: float in case[2]:
			c.combat.attacks.multiplier(bonus)
		measures.end(c.combat)
		for i in 2:
			near(measures.last_level[i], case[3][i], 0.0001, str(case))
	var early := SimMeasures.new()
	var c := _fight(5)
	c.state.hero_upgrades[&"pala_affilata"] = 3
	early.begin(c.combat)
	c.combat.attacks.multiplier(1.0)
	early.end(c.combat)
	eq(early.last_level, [0.0, 0.0], "nei blocchi prima non conta")


## Misurare non cambia nulla: lo stesso combattimento con e senza dà lo stesso stato.
func test_measuring_changes_nothing() -> void:
	for number: int in [4, 9, 14]:
		var states := [false, true].map(func(measured: bool) -> Dictionary:
			var c := _fight(number)
			if measured:
				SimMeasures.new().begin(c.combat)
			while not c.combat.finished:
				c.combat.step()
			return c.state.to_dict())
		eq(states[1], states[0], "round %d" % number)


func test_record_has_the_measures() -> void:
	var c := RunController.new()
	var record: Dictionary = Simulate.play(c, 5, ORDER, BOSSES, BotReasoned.new())
	@warning_ignore("integer_division")
	eq(record.hits.size(), (record.round - 1) / 5 + 1)
	ok(record.hits.all(func(block: Array) -> bool: return block[0] > block[1] and block[1] >= 0), str(record.hits))
	eq(record.last_level.size(), 2)
	eq(record.health.size(), record.round)
	ok(record.health.all(func(part: float) -> bool: return part >= 0.0 and part <= 1.0), str(record.health))
	eq(record.repaired, {}, "senza il Cerusico nessuno ripara")


## Le riparazioni di tutti i round si sommano, ognuna alla sua voce.
func test_repairs_and_health() -> void:
	var measures := SimMeasures.new()
	for number: int in [1, 2]:
		var c := _fight(number)
		measures.begin(c.combat)
		c.state.hp = 17.0
		c.combat.repair(3.0, &"sutura")
		c.combat.repair(1.0, &"rattoppo")
		measures.end(c.combat)
	eq(measures.repaired, {&"sutura": 6.0, &"rattoppo": 2.0})
	eq(measures.health, [0.3, 0.3] as Array[float])


func _fight(number: int) -> RunController:
	var c := RunController.new()
	c.start(3)
	c.state.char_order = ORDER
	c.state.round = number
	c.state.phase = &"prep"
	c.ignite()
	return c
