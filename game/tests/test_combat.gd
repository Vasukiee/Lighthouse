extends TestCase
## I valori attesi sono quelli decisi per il gioco. I personaggi sono spenti.

const TICK := Combat.TICK
const HUGE_HP := 1e6


func test_naufrago_reaches_tower() -> void:
	var c := _combat()
	c.spawn(&"naufrago", 0.0, 14.0)
	_advance(c, 13.3)
	near(c.state.hp, 70.0, 0.001, "prima del contatto")
	var hits := _hit_times(c, 5.0)
	eq(hits.size(), 4)
	near(hits[0], 13.5, 0.1)
	for i in range(1, hits.size()):
		near(hits[i] - hits[i - 1], 1.5, 0.001, "colpo %d" % i)
	near(c.state.hp, 30.0)
	near(c.enemies[0].r, 0.5)
	near(c.state.stats.damage_to_tower_by_enemy[&"naufrago"], 40.0)


func test_attack_timer_keeps_remainder() -> void:
	# 1.52 s non è un multiplo del passo: arrotondando, in 60 s mancherebbe un colpo.
	Db.override("nemici.naufrago.intervallo_s", 1.52)
	var c := _combat()
	c.state.hp = HUGE_HP
	c.spawn(&"naufrago", 0.0, 0.5)
	var hits := _hit_times(c, 60.9)
	eq(hits.size(), 41)
	for i in hits.size():
		near(hits[i] - hits[0], 1.52 * i, TICK + 0.001, "colpo %d" % i)
	Db.reset()


func test_polena_stops_inside_light() -> void:
	var c := _combat()
	var e := c.spawn(&"polena", 0.0, 7.0)
	_advance(c, 1.35)
	near(c.state.hp, 70.0, 0.001, "in marcia non attacca")
	var hits := _hit_times(c, 8.0)
	near(e.r, 5.0)
	eq(hits.size(), 3)
	near(hits[1] - hits[0], 3.0)
	near(hits[2] - hits[1], 3.0)
	near(c.state.hp, 61.0)
	c.state.light_mode = &"stretta"
	_advance(c, 3.0)
	near(e.r, 3.0)
	c.state.light_mode = &"media"
	_advance(c, 1.0)
	near(e.r, 3.0, 0.001, "non torna indietro")


## Appena si ferma aspetta, e solo dopo lancia. Bloccata, il tempo non scorre. Gli altri colpiscono appena arrivano.
func test_polena_waits_before_throwing() -> void:
	var data := Db.enemy(&"polena")
	for held_s: float in [0.0, 0.8]:
		var c := _combat()
		_arrive(c, c.spawn(&"polena", 0.0, 6.0))
		var arrived := c.t
		_advance(c, 0.5)
		c.enemies[0].stun_t = held_s
		var hits := _hit_times(c, 5.0)
		near(hits[0] - arrived, data.attesa_s + held_s, 0.001, "ferma per %s s" % held_s)
		near(hits[1] - hits[0], data.intervallo_s)
	var born_there := _combat()
	born_there.spawn(&"polena", 0.0, 5.0)
	near(_hit_times(born_there, 2.0)[0], data.attesa_s, 0.001, "anche se compare già al suo posto")
	var common := _combat()
	common.spawn(&"naufrago", 0.0, 0.52)
	near(_hit_times(common, 1.0)[0], TICK, 0.001, "un Naufrago no")


## Spinta via o rimasta al buio, quando si ferma di nuovo aspetta da capo. Se la luce è cresciuta si ferma dov'è.
func test_polena_waits_again_after_moving() -> void:
	var wait: float = Db.enemy(&"polena").attesa_s
	var moves := {
		"spinta": func(c: Combat) -> void: c.push(c.enemies[0], 1.5),
		"al buio": func(c: Combat) -> void: c.state.light_mode = &"stretta",
		"spinta mentre la luce cresce": func(c: Combat) -> void:
			c.push(c.enemies[0], 1.5)
			c.state.light_mode = &"larga",
	}
	for why: String in moves:
		var c := _combat()
		var e := c.spawn(&"polena", 0.0, 6.0)
		_arrive(c, e)
		_advance(c, wait - 0.1)
		moves[why].call(c)
		c.step()
		_step_until(c, func() -> bool: return e.push_left_m <= 0.0)
		_arrive(c, e)
		var stopped := c.t
		near(_hit_times(c, 4.0)[0] - stopped, wait, 0.001, why)


## Muoversi non le fa lanciare prima del solito: tra un lancio e l'altro passa sempre almeno il suo intervallo.
func test_polena_keeps_her_rhythm() -> void:
	var c := _combat()
	var e := c.spawn(&"polena", 0.0, 6.0)
	_step_until(c, func() -> bool: return not _events(c, &"tower_hit").is_empty())
	var first := c.t
	# Due Falene tolgono un metro di luce.
	for i in 2:
		c.spawn(&"falena", 0.0, 5.5).stun_t = 1000.0
	near(_hit_times(c, 5.0)[0] - first, Db.enemy(&"polena").intervallo_s)
	near(e.r, 4.0, 0.001, "si è spostata davvero")


func test_falena_no_flicker() -> void:
	var c := _combat()
	c.state.hp = HUGE_HP
	var e := c.spawn(&"falena", 0.0, 6.5)
	_step_until(c, func() -> bool: return e.entered)
	c.step()
	near(c.light, 5.5)
	for i in 200:
		c.step()
		near(c.light, 5.5, 0.001, "falena a %s m" % e.r)
	for i in 5:
		c.spawn(&"falena", 0.0, 2.0)
	_advance(c, 0.1)
	near(c.light, 4.0, 0.001, "sei falene")
	c.state.light_mode = &"stretta"
	c.step()
	near(c.light, 3.0, 0.001, "minimo")
	c.state.light_mode = &"media"
	for falena: Enemy in c.enemies.duplicate():
		c.damage(falena, 100.0, &"becchino")
	c.spawn(&"naufrago", 0.0, 14.0)
	c.step()
	near(c.light, 6.0, 0.001, "tutte morte")


func test_enter_and_leave() -> void:
	var c := _combat()
	var e := c.spawn(&"naufrago", 0.0, 6.2)
	eq(c.enemies[0].lit, false)
	_step_until(c, func() -> bool: return e.lit)
	ok(e.r <= 6.0 and e.entered)
	c.state.light_mode = &"stretta"
	c.step()
	eq(e.lit, false)
	eq(e.entered, true, "l'ingresso resta")
	_step_until(c, func() -> bool: return e.lit)
	eq(_events(c, &"enter").size(), 2)
	eq(_events(c, &"leave").size(), 1)


func test_grappolo_splits() -> void:
	var c := _combat()
	var parent := c.spawn(&"grappolo", 1.0, 5.0)
	c.damage(parent, 1000.0, &"becchino")
	eq(c.enemies.size(), 3)
	for larva in c.enemies:
		eq(larva.kind, &"larva")
		near(larva.max_hp, 10.0)
		near(larva.r, 5.0, 0.4)
		near(larva.angle, 1.0, 0.2)
	eq(_events(c, &"split").size(), 1)
	while not c.enemies.is_empty():
		c.step()
		eq(c.finished, false)
		c.damage(c.enemies[0], 1000.0, &"becchino")
	c.step()
	ok(c.finished and c.won)


func test_split_at_tower_stays_outside() -> void:
	var c := _combat()
	for i in 30:
		c.damage(c.spawn(&"grappolo", 0.0, 0.5), 1000.0, &"becchino")
	eq(c.enemies.size(), 90)
	for larva in c.enemies:
		ok(larva.r >= 0.5, "larva a %s m" % larva.r)


func test_granchio_armor() -> void:
	var c := _combat()
	var e := c.spawn(&"granchio", 0.0, 10.0)
	c.damage(e, 21.0, &"becchino")
	near(e.hp, 67.0)
	c.damage(e, 2.0, &"becchino")
	near(e.hp, 66.0)
	var bare := c.spawn(&"naufrago", 0.0, 10.0)
	c.damage(bare, 2.0, &"becchino")
	near(bare.hp, 24.0)


func test_damage_records() -> void:
	var c := _combat()
	_advance(c, 1.0, true)
	var e := c.spawn(&"naufrago", 0.0, 10.0)
	c.damage(e, 15.0, &"becchino")
	c.damage(e, 15.0, &"veggente")
	# Un nemico già morto non muore due volte.
	c.damage(e, 15.0, &"veggente")
	near(c.state.stats.damage_by_char[&"becchino"], 15.0)
	near(c.state.stats.damage_by_char[&"veggente"], 11.0, 0.001, "solo la salute tolta davvero")
	eq(c.state.stats.kill_times[1].size(), 1)
	near(c.state.stats.kill_times[1][0], 1.0)
	eq(c.state.oil, 21)
	eq(_events(c, &"die").size(), 1)


func test_salt() -> void:
	var c := _combat()
	c.state.upgrades[&"sale"] = 5
	var e := c.spawn(&"naufrago", 0.0, 5.5)
	var slow: float = 5 * Db.upgrade(&"sale").rallentamento
	near(_speed(c, e), e.data.velocita * (1.0 - slow), 0.001, "nella fascia esterna")
	near(e.slow, slow)
	var inner := c.spawn(&"naufrago", 0.0, 6.0 - 2.1)
	near(_speed(c, inner), 1.0, 0.001, "dentro la fascia")
	var outer := c.spawn(&"naufrago", 0.0, 6.5)
	near(_speed(c, outer), 1.0, 0.001, "al buio")


func test_stunned_does_not_attack() -> void:
	var c := _combat()
	var e := c.spawn(&"naufrago", 0.0, 0.5)
	c.step()
	near(c.state.hp, 60.0)
	var timer := e.attack_t
	e.stun_t = 2.0
	_advance(c, 2.0)
	near(c.state.hp, 60.0)
	near(e.attack_t, timer, 0.001, "tempo d'attacco fermo")
	_advance(c, 1.5)
	near(c.state.hp, 50.0, 0.001, "finito il blocco riprende")
	var walker := c.spawn(&"naufrago", 0.0, 10.0)
	walker.stun_t = 1.0
	_advance(c, 1.0)
	near(walker.r, 10.0)
	_advance(c, 1.0)
	near(walker.r, 9.0)


func test_oil() -> void:
	for debt: int in [0, 3]:
		var c := _combat()
		c.state.debt_rounds = debt
		var gained: Array[int] = []
		for kind: StringName in [&"naufrago", &"larva", &"palombaro"]:
			var before := c.state.oil
			c.damage(c.spawn(kind, 0.0, 10.0), 1000.0, &"becchino")
			gained.append(c.state.oil - before)
		eq(gained, [1, 0, 30] if debt == 0 else [0, 0, 30], "debito %d" % debt)


func test_tide() -> void:
	var c := _combat()
	_advance(c, 90.0, true)
	near(c.state.hp, 70.0, 0.001, "prima della marea")
	_advance(c, 5.0, true)
	near(c.state.hp, 60.0, 0.5)
	_advance(c, 5.0, true)
	near(c.state.hp, 45.0, 0.5, "aumenta di 1 ogni 5 s")
	eq(_events(c, &"tide").size(), 1)


func test_tide_ends_round() -> void:
	var c := _combat()
	c.state.upgrades[&"mura"] = 5
	c.state.hp = c.state.max_hp()
	c.spawn(&"naufrago", 0.0, 14.0).stun_t = 1000.0
	_step_until(c, func() -> bool: return c.finished)
	ok(c.finished and not c.won)
	ok(c.t > 90.0 and c.t < 135.0, "finito a %s s" % c.t)
	eq(c.state.hp, 0.0)


func test_spawn_schedule() -> void:
	var first: Array[StringName] = [&"naufrago", &"levriero", &"naufrago"]
	var single: Array[StringName] = [&"naufrago"]
	var sides: Array[float] = [1.0, 2.0, 3.0]
	var round_def := {bosses = [&"banco"], groups = [
		{side = sides[0], enemies = first}, {side = sides[1], enemies = first},
		{side = sides[2], enemies = single}]}
	var c := _combat(5, round_def)
	c.state.hp = HUGE_HP
	var spawned: Array[Dictionary] = []
	while c.t < 30.0:
		var time := c.t
		c.step()
		for event in _events(c, &"spawn"):
			var e := _by_uid(c, event.uid)
			spawned.append({t = time, kind = e.kind, angle = e.angle})
		c.events.clear()
	eq(spawned.map(func(s: Dictionary) -> StringName: return s.kind), [&"banco"] + first + first + single)
	var times: Array[float] = [0.0, 0.0, 1.0, 2.0, 12.0, 13.0, 14.0, 24.0]
	for i in spawned.size():
		near(spawned[i].t, times[i], 0.051, "comparsa %d" % i)
		near(spawned[i].angle, sides[int(times[i] / 12.0)], deg_to_rad(12.0), "angolo %d" % i)
	ok(spawned[1].angle != spawned[2].angle, "stesso angolo")


func test_health() -> void:
	for number: int in [1, 5, 10, 15]:
		var c := _combat(number)
		var growth := 1.0 + 0.1 * (number - 1)
		near(c.spawn(&"naufrago", 0.0, 14.0).hp, 26.0 * growth, 0.001, "naufrago, round %d" % number)
		near(c.spawn(&"larva", 0.0, 14.0).hp, 10.0 * growth, 0.001, "larva, round %d" % number)
	near(_combat(5).spawn(&"palombaro", 0.0, 14.0).hp, 580.0)
	near(_combat(10).spawn(&"palombaro", 0.0, 14.0).hp, 725.0)
	near(_combat(15).spawn(&"palombaro", 0.0, 14.0).hp, 986.0)


## La crescita della partita libera è un valore a parte: le notti non la guardano, e il primo round ha sempre la salute
## scritta nel bestiario.
func test_free_game_grows_on_its_own() -> void:
	Db.override("regole.nemici.crescita_salute_libera", 0.5)
	for night in Nights.count() + 1:
		for number: int in [1, 5]:
			var c := Combat.new(RunState.new_run(3, night), {groups = [], bosses = []})
			c.state.round = number
			var growth: float = Db.rules().nemici.crescita_salute if night > 0 else 0.5
			near(c.spawn(&"naufrago", 0.0, 14.0).max_hp, Db.enemy(&"naufrago").salute * (1.0 + growth * (c.state.enemy_round() - 1)),
					0.001, "notte %d, round %d" % [night, number])
			near(c.spawn(&"palombaro", 0.0, 14.0).max_hp, float(Db.boss(&"palombaro").salute), 0.001, "i boss non cambiano")
	Db.reset()


func test_mark_needs_support() -> void:
	# Il Marchio è una passiva: con la Veggente attiva, i personaggi spenti o il Centro spento non c'è.
	var c := _combat(1)
	c.state.light_mode = &"larga"
	var boss := c.spawn(&"palombaro", 0.0, 5.0)
	var common := c.spawn(&"naufrago", 0.0, 14.0)
	c.step()
	eq(c.is_marked(boss), false, "personaggi spenti")
	c.attackers_enabled = true
	eq(c.is_marked(boss), true)
	eq(c.is_marked(common), false, "non è ancora entrato nel Centro")
	c.state.round = 6
	eq(c.is_marked(boss), false, "veggente attiva")
	c.state.round = 1
	c.state.light_mode = &"media"
	eq(c.is_marked(boss), false, "Centro spento")


func test_finished_does_nothing() -> void:
	var c := _combat()
	c.step()
	ok(c.finished and c.won)
	var time := c.t
	c.step()
	eq(c.t, time)


func test_same_seed_same_result() -> void:
	var results: Array[Dictionary] = []
	for record: bool in [true, false]:
		var s := _state(9, 14)
		var c := Combat.new(s, RoundGen.generate(s))
		c.attackers_enabled = false
		c.record_events = record
		# Si confronta ogni passo: alla fine i nemici sono morti e le differenze non si vedono più.
		var trace: Array[Array] = []
		while not c.finished:
			c.step()
			for e in c.enemies:
				trace.append([e.uid, e.kind, e.r, e.angle, e.hp])
			# Uccisioni regolari, così entrano in gioco anche i Grappoli.
			if not c.enemies.is_empty():
				c.damage(c.enemies[0], 5.0, &"becchino")
		eq(c.events.is_empty(), not record)
		results.append({t = c.t, state = s.to_dict(), trace = trace})
	ok(results[0] == results[1], "i due combattimenti sono diversi")


func test_angles_depend_on_seed() -> void:
	var members: Array[StringName] = [&"naufrago"]
	var round_def := {bosses = [], groups = [{side = 1.0, enemies = members}]}
	var angles := {}
	for number_seed: int in [1, 2, 3]:
		var c := Combat.new(_state(number_seed, 1), round_def)
		c.step()
		angles[c.enemies[0].angle] = true
	eq(angles.size(), 3)


## Un combattimento vuoto, con i personaggi spenti: i nemici si aggiungono con spawn().
func _combat(number := 1, round_def := {groups = [], bosses = []}) -> Combat:
	var c := Combat.new(_state(5, number), round_def)
	c.attackers_enabled = false
	return c


func _state(number_seed: int, number: int) -> RunState:
	var s := RunState.new_run(number_seed)
	s.char_order.assign([&"becchino", &"veggente", &"guardiano"])
	s.round = number
	# Le distanze di questi test sono pensate per una luce a 6 m.
	s.light_mode = &"media"
	return s


## Avanza di un certo tempo. Con `keep_open` un nemico innocuo tiene aperto il round.
func _advance(c: Combat, seconds: float, keep_open := false) -> void:
	var blocker: Enemy = null
	if keep_open:
		blocker = c.spawn(&"larva", 0.0, 14.0)
		blocker.stun_t = 1000.0
	for i in roundi(seconds / TICK):
		c.step()
	c.enemies.erase(blocker)


func _step_until(c: Combat, done: Callable) -> void:
	for i in 10000:
		if done.call():
			return
		c.step()
	ok(false, "condizione mai raggiunta")


## Avanza fino al passo in cui un nemico è al suo posto.
func _arrive(c: Combat, e: Enemy) -> void:
	_step_until(c, func() -> bool: return e.r <= c._stop_distance(e) + Combat.EPSILON)


## Gli istanti in cui il faro è stato colpito, avanzando di un certo tempo.
func _hit_times(c: Combat, seconds: float) -> Array[float]:
	var times: Array[float] = []
	c.events.clear()
	for i in roundi(seconds / TICK):
		c.step()
		for event in _events(c, &"tower_hit"):
			times.append(c.t)
		c.events.clear()
	return times


## Velocità di un nemico nel prossimo passo, in m/s.
func _speed(c: Combat, e: Enemy) -> float:
	c.step()
	return (e.prev_r - e.r) / TICK


func _events(c: Combat, type: StringName) -> Array[Dictionary]:
	return c.events.filter(func(event: Dictionary) -> bool: return event.type == type)


func _by_uid(c: Combat, uid: int) -> Enemy:
	for e in c.enemies:
		if e.uid == uid:
			return e
	return null
