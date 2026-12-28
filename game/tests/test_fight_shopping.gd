extends TestCase
## Acquisti durante il combattimento, e ripresa dal punto in cui si era arrivati.

const ORDER: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
## Salvataggi scritti dal codice del commit d108c13, installato sul telefono prima di questa regola.
const OLD_SAVES := "res://tests/salvataggi/versione_1_%s.dat"
## Percorso → valore, per tutto ciò che è cambiato con le creature distribuite fino alla fine e con il bilanciamento.
const OLD_VALUES := "res://tests/salvataggi/valori_di_prima.json"


func test_buy_needs_oil_and_level() -> void:
	var c := _fighting(1)
	_step(c, 100)
	c.state.oil = 19
	eq(c.buy(&"sale", 0), false, "olio insufficiente")
	c.state.oil = 20
	eq(c.buy(&"sale", 1), false, "livello diverso da quello mostrato")
	eq(c.buy(&"torre", 0), false, "id sconosciuto")
	eq(c.state.oil, 20)
	eq(c.state.stats.upgrades_bought, [])
	eq(c.buy(&"sale", 0), true, "olio esatto")
	eq(c.buy(&"sale", 0), false, "un doppio tocco vale una volta")
	eq([c.state.oil, c.state.upgrades[&"sale"]], [0, 1])
	eq(c.state.stats.upgrades_bought, [&"sale"])
	c.state.oil = 500
	c.state.upgrades[&"sale"] = 5
	eq(c.buy(&"sale", 5), false, "livello massimo")


func test_oil_earned_in_the_round_is_spent_in_it() -> void:
	var c := _fighting(1)
	c.state.oil = 19
	while c.state.oil < 20 and not c.combat.finished:
		eq(c.buy(&"mura", 0), false)
		_step(c, 1)
	ok(not c.combat.finished, "la prima uccisione arriva a metà round")
	eq(c.buy(&"mura", 0), true)
	eq(c.state.oil, 0)


func test_mura_and_sale_work_at_once() -> void:
	var c := _fighting(1)
	c.state.oil = 40
	c.state.hp = 50.0
	c.buy(&"mura", 0)
	eq([c.state.hp, c.state.max_hp()], [80.0, 110.0])
	c.combat.attackers_enabled = false
	var e := c.combat.spawn(&"naufrago", 0.0, 5.5)
	_step(c, 1)
	near(e.slow, 0.0)
	c.buy(&"sale", 0)
	_step(c, 1)
	near(e.slow, 0.1)


func test_riparazione_and_riserva_work_at_the_end_of_this_round() -> void:
	var c := _fighting(1)
	c.state.hp = 50.0
	c.state.oil = 35
	c.buy(&"riparazione", 0)
	c.buy(&"riserva", 0)
	eq([c.state.hp, c.state.oil], [50.0, 0])
	c.combat.finished = true
	c.combat.won = true
	c.finish_combat()
	eq([c.state.hp, c.state.oil], [59.0, 21])


## La Lente allarga la luce solo se era già al massimo.
func test_lente() -> void:
	for fighting: bool in [false, true]:
		for start: float in [7.0, 6.9, 4.0]:
			var c := _in_prep(1)
			c.set_light(start)
			if fighting:
				c.ignite()
				_step(c, 10)
			c.state.oil = 55
			eq(c.buy(&"lente", 0), true)
			var expected := 7.6 if start == 7.0 else start
			near(c.state.light, expected, 0.001, "da %s, in combattimento: %s" % [start, fighting])
			if fighting:
				near(c.combat.light, expected, 0.001, "subito")
				_step(c, 1)
				near(c.combat.light, expected)
			c.buy(&"lente", 1)
			near(c.state.light, 8.2 if start == 7.0 else start, 0.001, "ancora al massimo")


## Un livello ridà la luce tolta da una Falena, anche comprato quando è già entrata.
func test_lente_makes_up_for_a_falena() -> void:
	var c := _fighting(14)
	c.combat.attackers_enabled = false
	var before := c.combat.light
	c.combat.spawn(&"falena", 0.0, 5.0)
	# Al primo passo entra nella luce, dal secondo la accorcia.
	_step(c, 2)
	near(c.combat.light, before - 0.5)
	eq(c.buy(&"lente", 1), true)
	ok(c.combat.light >= before, "%s m, prima %s" % [c.combat.light, before])


func test_nothing_after_the_end() -> void:
	var c := _fighting(1)
	c.state.oil = 500
	while not c.combat.finished:
		_step(c, 1)
	eq(c.buy(&"mura", 0), false)
	eq(c.state.upgrades[&"mura"], 0)


## Con acquisti, Lente e pausa, a round normali e con ogni boss: stesso stato e stesso seguito.
func test_resume_is_exact() -> void:
	for boss: StringName in [&"", &"palombaro", &"soffio", &"banco"]:
		var label := "boss '%s'" % boss
		var store := SaveStore.new(temp_dir())
		var c := _fighting(7 if boss == &"" else 10, store, boss)
		_step(c, 90)
		eq(c.buy(&"lente", 1), true, label)
		_step(c, 133)
		eq(c.buy(&"mura", 1), true, label)
		eq(c.buy(&"sale", 1), true, label + ": due nello stesso passo")
		var bought := _picture(c)
		_step(c, 77)
		# Chiusura brusca: si torna all'ultimo acquisto.
		var sudden := _resumed(store)
		eq(_differences(_picture(sudden), bought), [], label + ": dopo l'acquisto")
		c.save_fight()
		var paused := _picture(c)
		var first := _resumed(store)
		eq(_differences(_picture(first), paused), [], label + ": dopo la pausa")
		eq(first.combat.events, [], "ciò che è già successo non si rivede")
		eq(first.combat.record_events, true)
		# La seconda ripresa parte da ciò che ha salvato la prima, dopo un altro acquisto.
		for game: RunController in [first, c]:
			_step(game, 41)
			eq(game.buy(&"riserva", 1), true, label)
			_step(game, 20)
		first.save_fight()
		var second := _resumed(store)
		eq(_differences(_picture(second), _picture(c)), [], label + ": seconda ripresa")
		for game: RunController in [second, c]:
			while not game.combat.finished:
				_step(game, 1)
			eq(game.finish_combat(), true)
		eq(second.state.to_dict(), c.state.to_dict(), label + ": fine del round")


## Lo stesso con gli Occhi: guadagnati e spesi in combattimento, mescolati agli acquisti con l'olio.
func test_resume_is_exact_with_hero_upgrades() -> void:
	for number: int in [3, 7, 12]:
		var store := SaveStore.new(temp_dir())
		var c := _in_prep(number, store)
		c.state.eyes = 100
		c.state.oil = 200
		var ids := Db.hero_upgrades_of(c.state.active())
		eq(c.buy(ids[0], 0), true)
		c.ignite()
		_step(c, 90)
		eq(c.buy(ids[1], 0), true, "round %d" % number)
		eq(c.buy(&"mura", c.state.upgrades[&"mura"]), true)
		while c.state.eyes < 35 and not c.combat.finished:
			_step(c, 1)
		eq(c.buy(ids[2], 0), true, "round %d: con gli Occhi appena presi" % number)
		var bought := _picture(c)
		_step(c, 30)
		eq(_differences(_picture(_resumed(store)), bought), [], "chiusura brusca")
		c.save_fight()
		var resumed := _resumed(store)
		eq(_differences(_picture(resumed), _picture(c)), [], "round %d" % number)
		eq(store.load_run().fight.purchases.map(func(p: Dictionary) -> StringName: return p.id), [ids[1], &"mura", ids[2]])
		for game: RunController in [resumed, c]:
			while not game.combat.finished:
				_step(game, 1)
			eq(game.finish_combat(), true)
		eq(resumed.state.to_dict(), c.state.to_dict(), "round %d: fine del round" % number)


## Una partita con seme e scelte uguali, mai interrotta, fa da confronto per ogni passo di pausa.
func test_resume_at_any_step() -> void:
	var store := SaveStore.new(temp_dir())
	var c := _fighting(10, store, &"banco")
	c.save_fight()
	eq(_differences(_picture(_resumed(store)), _picture(c)), [], "appena acceso")
	while not c.combat.finished:
		_step(c, 97)
		if not c.combat.finished:
			c.save_fight()
			eq(_differences(_picture(_resumed(store)), _picture(c)), [], "passo %d" % c.combat.tick)
	var saved := store.load_run()
	c.save_fight()
	eq(store.load_run(), saved, "a combattimento finito non si salva")


func test_what_is_saved() -> void:
	var store := SaveStore.new(temp_dir())
	var c := _in_prep(7, store)
	eq("fight" in store.load_run(), false, "fuori dal combattimento non c'è")
	c.save_fight()
	c.ignite()
	var at_ignite := c.state.to_dict()
	eq(store.load_run(), _with_fight(at_ignite, 0, []))
	_step(c, 60)
	eq(store.load_run(), _with_fight(at_ignite, 0, []), "niente scritture periodiche")
	c.buy(&"mura", 1)
	eq(store.load_run(), _with_fight(at_ignite, 60, [{tick = 60, id = &"mura"}]))
	_step(c, 5)
	c.save_fight()
	eq(store.load_run(), _with_fight(at_ignite, 65, [{tick = 60, id = &"mura"}]))


func test_old_saves_load() -> void:
	var phases := {ordine = &"order", carta = &"card", preparazione = &"prep", combattimento = &"combat"}
	for name: String in phases:
		var store := SaveStore.new(temp_dir())
		var bytes := FileAccess.get_file_as_bytes(OLD_SAVES % name)
		FileAccess.open(temp_dir().path_join(SaveStore.RUN_FILE), FileAccess.WRITE).store_buffer(bytes)
		var saved := store.load_run()
		eq(store.last_error, "", name)
		var c := _resumed(store)
		eq(c.state.phase, phases[name], name)
		eq(c.state.to_dict(), saved, name)
		eq([c.state.eyes, c.state.hero_upgrades.values().max()], [0, 0], name)
		eq(c.combat != null, name == "combattimento", name)
		if c.combat == null:
			continue
		eq([c.combat.tick, c.state.round], [0, 10])
		_step(c, 50)
		c.save_fight()
		eq(_differences(_picture(_resumed(store)), _picture(c)), [], "poi si salva come le altre")
		while not c.combat.finished:
			_step(c, 1)
		eq(c.finish_combat(), true)


## Scritto dal codice di 8f576b1: a metà combattimento, con acquisti e senza Occhi. Da "Accendi" in poi
## si rifà con le regole di adesso, quindi le creature già uccise ne danno.
func test_old_fight_with_purchases_loads() -> void:
	var store := SaveStore.new(temp_dir())
	var bytes := FileAccess.get_file_as_bytes(OLD_SAVES % "acquisti")
	FileAccess.open(temp_dir().path_join(SaveStore.RUN_FILE), FileAccess.WRITE).store_buffer(bytes)
	var saved := store.load_run()
	eq(store.last_error, "")
	eq([saved.eyes, saved.hero_upgrades.values().max()], [0, 0])
	var c := _resumed(store)
	eq([c.state.round, c.combat.tick], [7, 400])
	eq(c.state.stats.upgrades_bought.slice(-2), [&"riparazione", &"riparazione"])
	c.state.eyes = 35
	eq(c.buy(Db.hero_upgrades_of(c.state.active())[0], 0), true)


func test_impossible_fights() -> void:
	var store := SaveStore.new(temp_dir())
	var c := _in_prep(7, store)
	c.ignite()
	c.state.upgrades[&"mura"] = 5
	var good := c.state.to_dict()
	good.oil = 60
	good.eyes = 69
	var buy := func(tick: Variant, id: Variant) -> Dictionary: return {tick = tick, id = id}
	var rejected := {
		"id sconosciuto": [90, [buy.call(3, &"torre")]],
		"id di un altro tipo": [90, [buy.call(3, 7)]],
		"senza id": [90, [{tick = 3}]],
		"passo negativo": [90, [buy.call(-1, &"sale")]],
		"passo di un altro tipo": [90, [buy.call(3.0, &"sale")]],
		"non in ordine": [90, [buy.call(9, &"sale"), buy.call(8, &"lente")]],
		"oltre quello raggiunto": [90, [buy.call(91, &"sale")]],
		"raggiunto negativo": [-1, []],
		"raggiunto di un altro tipo": ["90", []],
		"non un acquisto": [90, [&"sale"]],
		"non un elenco": [90, 4],
		"troppo caro": [90, [buy.call(3, &"sale"), buy.call(3, &"lente")]],
		"già al massimo": [90, [buy.call(3, &"mura")]],
		"Occhi insufficienti": [90, [buy.call(3, &"sguardo_ardente"), buy.call(3, &"memoria")]],
		"di un altro personaggio": [90, [buy.call(3, &"pala_affilata")]],
		"a combattimento finito": [1 << 40, [buy.call(1 << 40, &"riserva")]],
	}
	for label: String in rejected:
		store.save_run(_with_fight(good, rejected[label][0], rejected[label][1]))
		eq(store.load_run(), {}, label)
		eq(store.last_error, "fight: valore impossibile", label)
		eq(RunController.new(store).resume(), false, label)
	for fight: Variant in [3, {}, null]:
		var data := good.duplicate()
		data.fight = fight
		store.save_run(data)
		eq(store.load_run(), {}, str(fight))
	var preparing := _with_fight(good, 0, [])
	preparing.phase = &"prep"
	store.save_run(preparing)
	eq(store.load_run(), {}, "in preparazione non c'è un combattimento")
	store.save_run(_with_fight(good, 90, [buy.call(3, &"sale")]))
	ok(not store.load_run().is_empty(), "olio sufficiente")
	store.save_run(_with_fight(good, 90, [buy.call(3, &"sguardo_ardente")]))
	ok(not store.load_run().is_empty(), "Occhi sufficienti")


## Se con valori nuovi il round finisce prima del passo salvato, la partita non si perde.
func test_fight_shorter_than_saved() -> void:
	var store := SaveStore.new(temp_dir())
	var c := _in_prep(1, store)
	c.ignite()
	store.save_run(_with_fight(c.state.to_dict(), 100000, []))
	var resumed := _resumed(store)
	eq(resumed.combat.finished, true)
	eq(resumed.finish_combat(), true)


## Salvate con i valori di prima. In preparazione si continua; a metà combattimento si riprende, o si
## rifiuta con il solito avviso se ciò che era stato fatto non torna: gli acquisti dell'eroe costano di più.
func test_saves_with_the_old_values() -> void:
	var store := SaveStore.new(temp_dir())
	var resumed := 0
	for active: StringName in ORDER:
		for number in range(11, 16):
			for number_seed in range(1, 5):
				var label := "%s, round %d, seme %d" % [active, number, number_seed]
				var saved := _saved_with_old_values(active, number, number_seed)
				store.save_run(saved[0])
				var c := _resumed(store)
				eq([c.state.phase, c.state.round], [&"prep", number], label)
				eq(c.ignite(), true, label)
				_finish(c, label)
				store.save_run(saved[1])
				if store.load_run().is_empty():
					eq(store.last_error, "fight: valore impossibile", label)
					continue
				resumed += 1
				c = _resumed(store)
				eq([c.state.phase, c.state.round], [&"combat", number], label)
				_finish(c, label)
	ok(resumed > 0, "nessun combattimento ripreso")


## Una partita in preparazione e la stessa a metà combattimento, con acquisti e un ordine, come le salvava il
## gioco prima del cambiamento.
func _saved_with_old_values(active: StringName, number: int, number_seed: int) -> Array[Dictionary]:
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OLD_VALUES))
	for path: String in old:
		Db.override(path, old[path])
	var c := _in_prep(number)
	c.state.seed = number_seed
	c.state.char_order.assign(ORDER.filter(func(id: StringName) -> bool: return id != active) + [active])
	c.state.cards.assign([&"nome_sulla_lapide", &"ultimo_metro", &"debito"])
	c.set_light(5.0)
	c.state.eyes = 0
	var preparing := c.state.to_dict()
	c.ignite()
	_step(c, 60)
	eq(c.buy(&"lente", 1), true)
	# Metà delle partite compra anche per l'eroe, appena può.
	if number_seed % 2 == 0:
		while c.state.eyes < 15 and not c.combat.finished:
			_step(c, 1)
		c.buy(Db.hero_upgrades_of(active)[0], 0)
	_step(c, 40)
	match active:
		&"becchino":
			c.give_order({kind = &"fossa", x = 1.0, y = 1.0})
		&"guardiano":
			c.give_order({kind = &"direction", angle = 1.0})
		&"veggente":
			for e in c.combat.enemies:
				if c.combat.attacks.can_hit(e):
					c.give_order({kind = &"target", uid = e.uid})
					break
	_step(c, 40)
	var fighting := c._saved()
	Db.reset()
	return [preparing, fighting]


## Combatte fino in fondo e chiude il round.
func _finish(c: RunController, label: String) -> void:
	while not c.combat.finished:
		_step(c, 1)
	eq(c.finish_combat(), true, label)


## In preparazione al round dato, con un livello di tutto e olio in abbondanza dal secondo round.
func _in_prep(number: int, store: SaveStore = null, boss := &"") -> RunController:
	var c := RunController.new(store)
	c.start(4)
	c.choose_order(ORDER)
	c.choose_card(c.state.offered[0])
	c.state.char_card = &""
	c.state.round = number
	if boss != &"":
		c.state.boss_order.erase(boss)
		c.state.boss_order.insert(1, boss)
	if number > 1:
		for id: StringName in c.state.upgrades:
			c.state.upgrades[id] = 1
		c.state.cards.assign([&"epitaffio", &"occhi_chiusi", &"faro_puntato"])
		c.state.oil = 200
	c.set_light(99.0)
	return c


func _fighting(number: int, store: SaveStore = null, boss := &"") -> RunController:
	var c := _in_prep(number, store, boss)
	c.ignite()
	return c


func _step(c: RunController, count: int) -> void:
	for i in count:
		c.combat.step()


func _resumed(store: SaveStore) -> RunController:
	var c := RunController.new(store)
	eq(c.resume(), true, store.last_error)
	return c


func _with_fight(state: Dictionary, tick: Variant, purchases: Variant) -> Dictionary:
	var data := state.duplicate(true)
	data.fight = {tick = tick, purchases = purchases}
	return data


## Tutto ciò da cui dipende il seguito: partita, nemici, attesa, tempi degli attacchi, caso.
func _picture(c: RunController) -> Dictionary:
	return _values(c.combat)


func _values(object: Object) -> Dictionary:
	var result := {}
	for property in object.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and property.name not in ["events", "record_events"]:
			result[property.name] = _plain(object.get(property.name))
	return result


func _plain(value: Variant) -> Variant:
	if value is RunState:
		return value.to_dict()
	if value is RandomNumberGenerator:
		return [value.seed, value.state]
	if value is WeakRef:
		return null
	if value is Object:
		return _values(value)
	if value is Array:
		return value.map(_plain)
	# Una copia: l'originale cambia mentre il combattimento va avanti.
	return value.duplicate(true) if value is Dictionary else value


## Dove due immagini sono diverse, con i due valori.
func _differences(a: Variant, b: Variant, path := "") -> Array[String]:
	var result: Array[String] = []
	if a is Dictionary and b is Dictionary and a.keys() == b.keys():
		for key: Variant in a:
			result.append_array(_differences(a[key], b[key], "%s/%s" % [path, key]))
	elif a is Array and b is Array and a.size() == b.size():
		for i in a.size():
			result.append_array(_differences(a[i], b[i], "%s/%d" % [path, i]))
	elif not is_same(a, b) and var_to_str(a) != var_to_str(b):
		result.append("%s: %s, %s" % [path, a, b])
	return result
