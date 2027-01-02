extends TestCase
## Acquisti durante il combattimento, e ripresa dal punto in cui si era arrivati.

const ORDER: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
## Percorso → un valore diverso da quello di adesso, che cambia come va un combattimento.
const OTHER_VALUES := {
	"nemici.naufrago.salute": 20, "nemici.polena.salute": 35, "nemici.granchio.salute": 60,
	"nemici.levriero.danno": 5, "boss.palombaro.salute": 300, "boss.banco.figli": 4,
	"personaggi.becchino.danno": 21, "personaggi.becchino.passiva.durata_s": 0.5,
	"personaggi.veggente.passiva.danno_subito": 0.3, "personaggi.guardiano.nemici": 2,
	"personaggi.guardiano.passiva.spinta_m": 1, "carte.nome_sulla_lapide.barra": 0.03,
	"regole.luce.modi.media.raggio_m": 5.5, "regole.fasce.bonus_danno": 0.1, "regole.composizione.base": 8,
	"regole.faro.salute": 100,
}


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
	eq([c.state.hp, c.state.max_hp()], [85.0, 105.0])
	c.combat.attackers_enabled = false
	var e := c.combat.spawn(&"naufrago", 0.0, c.combat.light - 0.5)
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


## La Lente allarga solo la luce Larga, e subito.
func test_lente() -> void:
	var step: float = Db.upgrade(&"lente").raggio_m
	for fighting: bool in [false, true]:
		for mode in Db.LIGHT_MODES:
			var c := _in_prep(1)
			c.set_light(mode)
			var start := c.state.light
			var gain := step if mode == &"larga" else 0.0
			if fighting:
				c.ignite()
				_step(c, 10)
			c.state.oil = 55
			eq(c.buy(&"lente", 0), true)
			var expected := start + gain
			near(c.state.light, expected, 0.001, "%s, in combattimento: %s" % [mode, fighting])
			if fighting:
				near(c.combat.light, expected, 0.001, "subito")
				_step(c, 1)
				near(c.combat.light, expected)
			c.buy(&"lente", 1)
			near(c.state.light, start + 2.0 * gain, 0.001, "%s: secondo livello" % mode)


## Un livello allarga anche la luce che una Falena sta accorciando.
func test_lente_with_a_falena_inside() -> void:
	var c := _fighting(14)
	c.combat.attackers_enabled = false
	var before := c.combat.light
	c.combat.spawn(&"falena", 0.0, 5.0)
	# Al primo passo entra nella luce, dal secondo la accorcia.
	_step(c, 2)
	var shorter: float = before - Db.enemy(&"falena").accorcia_m
	near(c.combat.light, shorter)
	eq(c.buy(&"lente", 1), true)
	near(c.combat.light, shorter + Db.upgrade(&"lente").raggio_m)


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
		c.state.eyes = 50
		c.state.oil = 200
		var ids := Db.hero_upgrades_of(c.state.active())
		eq(c.buy(ids[0], 0), true)
		c.ignite()
		_step(c, 90)
		eq(c.buy(ids[1], 0), true, "round %d" % number)
		eq(c.buy(&"mura", c.state.upgrades[&"mura"]), true)
		while c.state.eyes < 20 and not c.combat.finished:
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


## Chiusa l'app con qualcuno afferrato, segnato o spinto, il combattimento riprende identico passo per passo.
func test_resume_in_the_middle_of_the_passives() -> void:
	# Ciò che le due passive in supporto stanno facendo a un nemico, con ciascun eroe attivo.
	var busy := {
		&"becchino": func(e: Enemy) -> bool: return e.bands_entered.has(&"cuore") and e.stun_t > 0.0,
		&"veggente": func(e: Enemy) -> bool: return e.marked,
		&"guardiano": func(e: Enemy) -> bool: return e.push_left_m > 0.0,
	}
	# Nei round con un boss: lui resta in piedi abbastanza da attraversare ogni fascia.
	for active in ORDER:
		var store := SaveStore.new(temp_dir())
		var c := _in_prep(5 + 5 * ORDER.find(active), store)
		c.set_light(&"larga")
		c.ignite()
		var pending := ORDER.filter(func(id: StringName) -> bool: return id != active)
		# Le partite riprese, ciascuna da un salvataggio diverso: vanno avanti insieme a quella mai interrotta.
		var resumed: Array[RunController] = []
		while not c.combat.finished:
			for game: RunController in resumed + [c]:
				game.combat.events.clear()
				_step(game, 1)
			for game in resumed:
				var label := "%s combatte, passo %d" % [active, c.combat.tick]
				eq(_differences(_plain(game.combat.events), _plain(c.combat.events)), [], label)
				if c.combat.tick % 10 == 0:
					eq(_differences(_picture(game), _picture(c)), [], label)
			for id: StringName in pending.duplicate():
				if c.combat.enemies.any(busy[id]):
					pending.erase(id)
					c.save_fight()
					resumed.append(_resumed(store))
					eq(_differences(_picture(resumed[-1]), _picture(c)), [], "%s, passiva di %s" % [active, id])
					ok(resumed[-1].combat.enemies.any(busy[id]), "%s, passiva di %s" % [active, id])
		for game: RunController in resumed + [c]:
			eq(game.finish_combat(), true)
		for game in resumed:
			eq(game.state.to_dict(), c.state.to_dict(), "%s: fine del round" % active)
		eq(pending, [], "%s: viste tutte e due le passive" % active)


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


func test_impossible_fights() -> void:
	var store := SaveStore.new(temp_dir())
	var c := _in_prep(7, store)
	c.ignite()
	c.state.upgrades[&"mura"] = 5
	var good := c.state.to_dict()
	good.oil = 60
	good.eyes = 39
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
		"di un altro personaggio": [90, [buy.call(3, &"pala_affilata")]],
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


## Un acquisto che adesso non si può pagare, o arrivato a round finito, è di un'altra versione: la partita non si
## perde, e il round riparte da "Accendi" con tutto ciò che si aveva.
func test_fight_that_does_not_fit_restarts() -> void:
	var store := SaveStore.new(temp_dir())
	var c := _in_prep(7, store)
	c.ignite()
	c.state.upgrades[&"mura"] = 5
	var good := c.state.to_dict()
	good.oil = 60
	good.eyes = 39
	for case: Array in [
		[90, [[3, &"sale"], [3, &"lente"]], "troppo caro"], [90, [[3, &"mura"]], "già al massimo"],
		[90, [[3, &"sguardo_ardente"], [3, &"memoria"]], "Occhi insufficienti"],
		[1 << 40, [[1 << 40, &"riserva"]], "a combattimento finito"],
	]:
		store.save_run(_with_fight(good, case[0], case[1].map(func(buy: Array) -> Dictionary: return {tick = buy[0], id = buy[1]})))
		for i in 2:
			var again := _resumed(store)
			eq([again.combat.tick, again.combat.finished, again.combat.record_events], [0, false, true], case[2])
			eq(again.state.to_dict(), good, case[2])
			_step(again, 5)
			again.save_fight()
			eq(store.load_run().fight, {tick = 5, purchases = []}, case[2])
			store.save_run(_with_fight(good, case[0], case[1].map(func(buy: Array) -> Dictionary: return {tick = buy[0], id = buy[1]})))


## Se con valori nuovi il faro cade prima del passo salvato non si riapre una partita già persa.
func test_fight_lost_before_the_saved_step_restarts() -> void:
	var store := SaveStore.new(temp_dir())
	var c := _in_prep(14, store)
	c.state.hp = 1.0
	# Con l'Epitaffio, che vale anche con il Guardiano, si vince.
	c.state.cards.erase(&"epitaffio")
	c.ignite()
	store.save_run(_with_fight(c.state.to_dict(), 100000, []))
	while not c.combat.finished:
		_step(c, 1)
	eq(c.combat.won, false, "così si perde")
	var resumed := _resumed(store)
	eq([resumed.combat.tick, resumed.combat.finished, resumed.state.hp], [0, false, 1.0])


## Se con valori nuovi il round si vince prima del passo salvato, si riprende dalla sua fine.
func test_fight_shorter_than_saved() -> void:
	var store := SaveStore.new(temp_dir())
	var c := _in_prep(1, store)
	c.ignite()
	store.save_run(_with_fight(c.state.to_dict(), 100000, []))
	var resumed := _resumed(store)
	eq(resumed.combat.finished, true)
	eq(resumed.finish_combat(), true)


## Salvate con valori diversi da quelli di adesso, come dopo un bilanciamento. In preparazione si continua; a metà combattimento si riprende,
## o si riparte da "Accendi" se ciò che era stato fatto non torna: gli acquisti dell'eroe costano di più.
func test_saves_with_other_values() -> void:
	var store := SaveStore.new(temp_dir())
	var resumed := []
	var restarted := []
	for active: StringName in ORDER:
		for number in range(11, 16):
			for number_seed in range(1, 5):
				var label := "%s, round %d, seme %d" % [active, number, number_seed]
				var saved := _saved_with_other_values(active, number, number_seed)
				store.save_run(saved[0])
				var c := _resumed(store)
				eq([c.state.phase, c.state.round], [&"prep", number], label)
				eq(c.ignite(), true, label)
				_finish(c, label)
				store.save_run(saved[1])
				c = _resumed(store)
				(restarted if c.combat.tick == 0 else resumed).append(label)
				eq([c.state.phase, c.state.round], [&"combat", number], label)
				_finish(c, label)
	ok(resumed.size() > 0, "nessun combattimento ripreso")
	ok(restarted.size() > 0, "nessun combattimento ricominciato")


## Salvate davvero dalla 0.5.1 a metà combattimento, con una sincronia e il terzo che combatte: allora dormiva, adesso
## vale. Tutte e due contro un boss, che dalla 0.9 si comporta in un altro modo: la prima riparte da "Accendi", perché un
## acquisto non si può più pagare; la seconda riprende dallo stesso passo con tutto ciò che si era fatto.
func test_synergies_of_the_0_5_1() -> void:
	# File → la carta e il passo.
	var saves := {
		"sincronia": [&"epitaffio", 0],
		"sincronia_ultimo_round": [&"fossa_luminosa", 499],
	}
	var store := SaveStore.new(temp_dir())
	for name: String in saves:
		FileAccess.open(temp_dir().path_join(SaveStore.RUN_FILE), FileAccess.WRITE) \
				.store_buffer(FileAccess.get_file_as_bytes("res://tests/salvataggi/versione_2_0.5.1_%s.dat" % name))
		var card: StringName = saves[name][0]
		var c := _resumed(store)
		eq([c.state.synergy_on(card), c.state.active() in Db.card(card).di], [true, false], name)
		eq([c.combat.tick, c.combat.finished], [saves[name][1], false], name)
		eq(c.state.round % 5, 0, name)
		if saves[name][1] == 0:
			eq(c._actions, [], name)
			_finish(c, name)
			continue
		var saved := store.load_run()
		eq(c._actions, Array(saved.fight.purchases, TYPE_DICTIONARY, &"", null), name)
		_step(c, 1)
		c.save_fight()
		eq(_differences(_picture(_resumed(store)), _picture(c)), [], "%s: da qui in poi torna uguale" % name)
		var order := c.state.char_order.duplicate()
		_finish(c, name)
		ok(c.state.phase != &"lost", name)
		eq(c.state.char_order, order, name)


## Salvate davvero dalla 0.6 a metà combattimento, dopo onde della Risacca e lanci delle Polene. Con le regole di adesso
## va un poco in un altro modo, ma si riprende dallo stesso passo con tutto ciò che si era fatto; se un acquisto non si
## può più pagare si riparte da "Accendi". La partita non si perde mai.
func test_runs_of_the_0_6_go_on() -> void:
	# File → la notte, il round, il passo, [salute, olio, Occhi, uccisi] che si vedevano nella 0.6, e se si riprende da lì.
	var saves := {
		"versione_2_0.6_combattimento": [0, 8, 160, [137.0, 15, 0, 2], true],
		"versione_2_0.6_non_torna": [0, 13, 480, [195.0, 0, 50, 13], false],
		"notte_versione_1_0.6_combattimento": [3, 4, 200, [137.0, 0, 11, 5], true],
	}
	for name: String in saves:
		var campaign: bool = saves[name][0] != 0
		var file := SaveStore.NIGHT_FILE if campaign else SaveStore.RUN_FILE
		FileAccess.open(temp_dir().path_join(file), FileAccess.WRITE) \
				.store_buffer(FileAccess.get_file_as_bytes("res://tests/salvataggi/%s.dat" % name))
		_as_before_0_6_1()
		var before := _resumed(SaveStore.new(temp_dir()), campaign)
		eq([before.combat.tick, _seen(before)], [saves[name][2], saves[name][3]], "%s: con le regole di allora" % name)
		Db.reset()
		_with_waves_of_the_0_8()
		var store := SaveStore.new(temp_dir())
		var c := _resumed(store, campaign)
		eq([c.state.night, c.state.round, c.state.phase, c.combat.finished], [saves[name][0], saves[name][1], &"combat", false], name)
		var goes_on: bool = saves[name][4]
		eq([c.combat.tick, c._actions], [saves[name][2], before._actions] if goes_on else [0, []], name)
		ok(_seen(c) != saves[name][3], "%s: qualcosa è cambiato" % name)
		_step(c, 1)
		c.save_fight()
		eq(_differences(_picture(_resumed(store, campaign)), _picture(c)), [], "%s: da qui in poi torna uguale" % name)
		_finish(c, name)
		# Un round ripartito da capo e lasciato solo si può perdere: dipende dai danni di adesso, non dal salvataggio.
		ok(not goes_on or c.state.phase != &"lost", name)


## Salvate davvero dalla 0.6.1 mentre combatte la Veggente. Adesso la sua barra sale anche con le morti e dà danno: il
## combattimento va un poco in un altro modo, ma riprende dallo stesso passo con ciò che si era fatto.
func test_runs_of_the_0_6_1_go_on() -> void:
	_with_waves_of_the_0_8()
	# File → la notte, il round, il passo, la barra e [salute, olio, Occhi, uccisi] che si vedevano nella 0.6.1.
	var saves := {
		"versione_2_0.6.1_visioni_combattimento": [0, 7, 380, 0.24, [140.0, 14, 38, 10]],
		"notte_versione_1_0.6.1_visioni_combattimento": [4, 2, 460, 0.2925, [105.0, 21, 11, 12]],
	}
	for name: String in saves:
		var campaign: bool = saves[name][0] != 0
		var file := SaveStore.NIGHT_FILE if campaign else SaveStore.RUN_FILE
		FileAccess.open(temp_dir().path_join(file), FileAccess.WRITE) \
				.store_buffer(FileAccess.get_file_as_bytes("res://tests/salvataggi/%s.dat" % name))
		var store := SaveStore.new(temp_dir())
		var saved := store.load_run(campaign)
		var c := _resumed(store, campaign)
		eq([c.state.night, c.state.round, c.state.phase, c.state.active()], [saves[name][0], saves[name][1], &"combat", &"veggente"], name)
		eq([c.combat.tick, c._actions], [saves[name][2], saved.fight.purchases], name)
		ok(not c._actions.is_empty(), name)
		ok(c.state.growth[&"veggente"] > saves[name][3], "%s: la barra adesso è più piena" % name)
		var was: Array = saves[name][4]
		var now := _seen(c)
		ok(range(was.size()).all(func(i: int) -> bool: return now[i] >= was[i]), "%s: niente di meno di prima, %s" % [name, now])
		_step(c, 1)
		c.save_fight()
		eq(_differences(_picture(_resumed(store, campaign)), _picture(c)), [], "%s: da qui in poi torna uguale" % name)
		_finish(c, name)
		ok(c.state.phase != &"lost", name)
	Db.reset()


## Salvate davvero dalla 0.8.1 mentre combatte la Veggente. Adesso colpisce prima chi è già al faro, e fa
## meno danno: il combattimento può andare in un altro modo, ma non si perde mai.
func test_runs_of_the_0_8_1_go_on() -> void:
	# File → la notte, il round, il passo e la salute del faro che si vedeva nella 0.8.1.
	var saves := {
		"versione_2_0.8.1_combattimento": [0, 11, 250, 210.0],
		"notte_versione_1_0.8.1_combattimento": [24, 14, 500, 40.0],
	}
	# Con il danno di allora si vede solo la regola di chi colpire; con quello di adesso conta che non si perda niente.
	for then: bool in [true, false]:
		Db.reset()
		_with_waves_of_the_0_8()
		Db.override("notti.24.a", 16.5)
		if then:
			Db.override("personaggi.veggente.danno", 22)
		for name: String in saves:
			var campaign: bool = saves[name][0] != 0
			var file := SaveStore.NIGHT_FILE if campaign else SaveStore.RUN_FILE
			FileAccess.open(temp_dir().path_join(file), FileAccess.WRITE) \
					.store_buffer(FileAccess.get_file_as_bytes("res://tests/salvataggi/%s.dat" % name))
			var store := SaveStore.new(temp_dir())
			var saved := store.load_run(campaign)
			var c := _resumed(store, campaign)
			eq([c.state.night, c.state.round, c.state.phase, c.state.active()], [saves[name][0], saves[name][1], &"combat", &"veggente"], name)
			eq([c.combat.tick, c._actions], [saves[name][2], Array(saved.fight.purchases, TYPE_DICTIONARY, &"", null)], name)
			ok(not then or c.state.hp >= saves[name][3], "%s: il faro non sta peggio di prima" % name)
			if campaign and then:
				ok(c.state.hp > saves[name][3], "chi era al faro è morto prima")
			_step(c, 1)
			c.save_fight()
			eq(_differences(_picture(_resumed(store, campaign)), _picture(c)), [], "%s: da qui in poi torna uguale" % name)


## Le ondate della partita libera com'erano: con quelle di adesso un combattimento di allora ripartirebbe da "Accendi".
func _with_waves_of_the_0_8() -> void:
	Db.override("regole.nemici.crescita_salute.libera", 0.105)
	Db.override("regole.mare.per_punto", 0.0)
	Db.override("regole.composizione.per_round.libera", 1.4)


## Le regole che da allora cambiano come va un combattimento non ci sono. Poi serve Db.reset().
func _as_before_0_6_1() -> void:
	Db.override("personaggi.guardiano.passiva.vicino_m", 0)
	Db.override("nemici.polena.attesa_s", 0)
	Db.override("personaggi.veggente.danno", 22)
	Db.override("regole.nemici.crescita_salute.libera", 0.09)
	Db.override("regole.mare.per_punto", 0.0)
	Db.override("regole.composizione.per_round.libera", 1.4)


func _seen(c: RunController) -> Array:
	return [c.state.hp, c.state.oil, c.state.eyes, c.state.stats.kill_times.get(c.state.round, []).size()]


## Una partita in preparazione e la stessa a metà combattimento, con acquisti e un ordine, salvate con OTHER_VALUES.
func _saved_with_other_values(active: StringName, number: int, number_seed: int) -> Array[Dictionary]:
	for path: String in OTHER_VALUES:
		Db.override(path, OTHER_VALUES[path])
	for id in Db.ids(&"potenziamenti_eroe"):
		Db.override("potenziamenti_eroe.%s.costi" % id, [15, 30, 50])
	var c := _in_prep(number)
	c.state.seed = number_seed
	c.state.char_order.assign(ORDER.filter(func(id: StringName) -> bool: return id != active) + [active])
	c.state.cards.assign([&"nome_sulla_lapide", &"ultimo_metro", &"debito"])
	c.set_light(&"media")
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
		var others := Db.first_bosses().filter(func(id: StringName) -> bool: return id != boss)
		c.state.boss_order.assign([others[0], boss, others[1]])
	if number > 1:
		for id: StringName in c.state.upgrades:
			c.state.upgrades[id] = 1
		c.state.cards.assign([&"epitaffio", &"occhi_chiusi", &"faro_puntato"])
		c.state.oil = 200
	c.set_light(&"larga")
	return c


func _fighting(number: int, store: SaveStore = null, boss := &"") -> RunController:
	var c := _in_prep(number, store, boss)
	c.ignite()
	return c


func _step(c: RunController, count: int) -> void:
	for i in count:
		c.combat.step()


func _resumed(store: SaveStore, campaign := false) -> RunController:
	var c := RunController.new(store)
	eq(c.resume(campaign), true, store.last_error)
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
