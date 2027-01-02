extends TestCase
## Gli obiettivi: per ognuno chi lo ottiene e chi ci va vicino, quando si scrivono e cosa si ricava dal
## passato. Spec degli obiettivi.

const ORDER: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
const GUARDIAN_FIRST: Array[StringName] = [&"guardiano", &"becchino", &"veggente"]
const HUGE_HP := 1e6
const LAST := 15

## Gli id arrivati dal segnale, in ordine.
var _announced: Array[StringName] = []


## Un telefono che si spegne subito dopo aver scritto il profilo: la partita su disco resta quella di prima.
class DyingStore extends SaveStore:
	var dying := false
	var _dead := false

	func save_profile(d: Dictionary) -> bool:
		if not _dead:
			super(d)
			_dead = dying
		return true

	func save_run(d: Dictionary) -> void:
		if not _dead:
			super(d)

	func clear_run(campaign: int = 0) -> void:
		if not _dead:
			super(campaign)

	func append_history(entry: Dictionary) -> void:
		if not _dead:
			super(entry)


func test_eighteen_with_texts() -> void:
	eq(Achievements.ids().size(), 18)
	var hidden := Achievements.ids().filter(func(id: StringName) -> bool: return Db.achievement(id).nascosto)
	eq(hidden, [&"filo_di_fumo", &"colpo_alla_cieca"])
	eq(Db.text("obiettivi.mietitura.come"), "Uccidi 14 nemici in 10 secondi.")
	# Nessun testo svela una creatura a chi non l'ha ancora vista.
	for id in Achievements.ids():
		for creature in Bestiary.ids():
			var name := Db.text(Db.creature_path(creature) + ".nome").to_lower()
			ok(name not in (Db.text("obiettivi.%s.nome" % id) + Db.text("obiettivi.%s.come" % id)).to_lower(), id)


# --- Uno per uno: chi lo ottiene e chi ci va vicino ---

func test_prima_campana() -> void:
	eq(_after_round({round = 4}), [])
	eq(_after_round({round = 5}, _lose), [])
	ok(&"prima_campana" in _after_round({round = 5}))
	eq(_after_round({round = 8}), [&"prima_campana"], "una partita cominciata prima di questa versione")


func test_alba() -> void:
	ok(&"alba" not in _after_round({round = LAST - 1}))
	ok(&"alba" not in _after_round({round = LAST}, _lose))
	ok(&"alba" in _after_round({round = LAST}))


func test_cambio_della_guardia() -> void:
	var store := _store()
	for case: Array in [[&"guardiano", 1], [&"veggente", 2], [&"guardiano", 2], [&"becchino", 3],
			[&"cerusico", 4]]:
		var order := ORDER.duplicate()
		order.erase(case[0])
		order.append(case[0])
		order = order.slice(-3)
		var earned := _after_round({round = LAST, char_order = order}, _nothing, store)
		eq(&"cambio_della_guardia" in earned, case[1] == 4, str(case))
		eq(Achievements.progress(store.profile(), &"cambio_della_guardia"), Vector2i(case[1], 4), str(case))


## Il terzo cade a metà di un round, che poi si perde.
func test_tre_nomi() -> void:
	var store := _store({&"palombaro": _entry(1, 1), &"soffio": _entry(3, 0)})
	var beat := func(boss: StringName) -> Callable:
		return func(c: RunController) -> void:
			_kill(c.combat, c.combat.spawn(boss, 0.0, 2.0))
			_lose(c)
	eq(_after_round({round = 5}, beat.call(&"banco"), store), [], "il Soffio si è solo visto")
	eq(Achievements.progress(store.profile(), &"tre_nomi"), Vector2i(2, 3))
	eq(_after_round({round = 10}, beat.call(&"soffio"), store), [&"tre_nomi"])


func test_lume_di_candela() -> void:
	ok(&"lume_di_candela" not in _after_round({round = 5, light_mode = &"media"}))
	ok(&"lume_di_candela" not in _after_round({round = 6, light_mode = &"stretta"}), "senza boss")
	ok(&"lume_di_candela" not in _after_round({round = 5, light_mode = &"stretta"}, _lose))
	ok(&"lume_di_candela" in _after_round({round = 10, light_mode = &"stretta"}))


func test_mai_troppa_luce() -> void:
	var before := _lights(LAST - 1, &"media")
	var once := before.duplicate()
	once[3] = &"larga"
	for case: Array in [
		[before, &"stretta", true], [before, &"larga", false], [once, &"media", false],
		[before.slice(4), &"media", false],
	]:
		var earned := _after_round({round = LAST, lights_used = case[0], light_mode = case[1]})
		eq(&"mai_troppa_luce" in earned, case[2], str(case))
	ok(&"mai_troppa_luce" not in _after_round({round = LAST - 1, lights_used = before.slice(1), light_mode = &"media"}))


## Ogni round superato si annota da solo; sceglierla e poi cambiare idea non è usarla.
func test_lights_are_written_down() -> void:
	var c := _in_prep(null, {})
	for mode: StringName in [&"stretta", &"media"]:
		c.set_light(&"larga")
		c.set_light(mode)
		_fight(c)
	eq(c.state.lights_used, [&"stretta", &"media"])


func test_pacts() -> void:
	# [carte, mani pulite, tre firme]
	for case: Array in [
		[[&"doppia_pala", &"epitaffio", &"cristallo"], true, false],
		[[&"debito", &"epitaffio", &"cristallo"], false, false],
		[[&"debito", &"notte_corta", &"cristallo"], false, false],
		[[&"debito", &"notte_corta", &"olio_nero"], false, true],
	]:
		var set_cards := func(c: RunController) -> void: c.state.stats.cards_taken.assign(case[0])
		var earned := _after_round({round = LAST}, set_cards)
		eq([&"mani_pulite" in earned, &"tre_firme" in earned], case.slice(1), str(case[0]))
	var lost := func(c: RunController) -> void:
		c.state.stats.cards_taken.assign([&"debito", &"notte_corta", &"olio_nero"])
		_lose(c)
	eq(_after_round({round = LAST}, lost), [], "persa")


func test_niente_mura() -> void:
	ok(&"niente_mura" in _after_round({round = LAST}))
	for buying: bool in [true, false]:
		var c := _in_prep(_store(), {round = LAST, oil = 500})
		eq(c.buy(&"mura" if buying else &"lente", 0), true)
		_fight(c)
		eq(&"niente_mura" in _announced, not buying)


func test_mai_colpito() -> void:
	ok(&"mai_colpito" in _after_round({round = LAST}))
	ok(&"mai_colpito" not in _after_round({round = LAST - 1}), "non è ancora finita")
	ok(&"mai_colpito" not in _after_round({round = LAST}, _lose), "persa")
	# Un colpo, anche se poi la salute torna tutta.
	var hit := func(c: RunController) -> void:
		c.combat.attackers_enabled = false
		var e := c.combat.spawn(&"larva", 0.0, 0.5)
		c.combat.step()
		ok(c.state.hp < c.state.max_hp(), "ha colpito")
		c.state.hp = c.state.max_hp()
		_kill(c.combat, e)
	ok(&"mai_colpito" not in _after_round({round = LAST}, hit))
	var tide := func(c: RunController) -> void:
		c.combat.t = Db.rules().marea.inizio_s
		c.combat.step()
		ok(c.state.hp < c.state.max_hp(), "la marea sale")
	ok(&"mai_colpito" in _after_round({round = LAST}, tide), "la marea non è un colpo")
	ok(&"mai_colpito" in _after_round({round = LAST, cards = [&"vetro_incrinato"] as Array[StringName], hp = 40.0}), "né un patto")


## Un colpo in qualunque round vale fino alla fine, anche se l'app si chiude nel mezzo.
func test_mai_colpito_looks_at_the_whole_run() -> void:
	for hurt: bool in [true, false]:
		var store := _store()
		var c := _in_prep(store, {})
		_fight(c, func(fight: RunController) -> void:
			fight.combat.attackers_enabled = false
			var e := fight.combat.spawn(&"larva", 0.0, 0.5 if hurt else 2.0)
			fight.combat.step()
			_kill(fight.combat, e))
		c.state.hp = c.state.max_hp()
		c.state.round = LAST
		c.set_light(&"media")
		c = RunController.new(SaveStore.new(temp_dir()))
		eq(c.resume(), true)
		_fight(c)
		eq(&"mai_colpito" in _done(store), not hurt)


## Le partite già cominciate con la 0.5.1 possono darlo: i colpi li hanno annotati dal primo round.
func test_mai_colpito_in_an_older_run() -> void:
	for untouched: bool in [false, true]:
		var store := _store()
		FileAccess.open(temp_dir().path_join(SaveStore.RUN_FILE), FileAccess.WRITE) \
				.store_buffer(FileAccess.get_file_as_bytes("res://tests/salvataggi/versione_2_0.5.1_preparazione.dat"))
		var c := RunController.new(store)
		eq(c.resume(), true)
		eq(c.state.stats.damage_to_tower_by_enemy.is_empty(), false, "questa è stata colpita")
		if untouched:
			c.state.stats.damage_to_tower_by_enemy.clear()
		c.choose_artifact(&"")
		c.state.round = LAST
		_fight(c)
		eq(&"mai_colpito" in _done(store), untouched)


## Chi aveva "Nemmeno un graffio" con la regola della 0.6 lo riconquista giocando: sparisce solo quello, e lo storico non
## lo ridà.
func test_mai_colpito_replaces_the_old_one() -> void:
	var store := _store()
	var profile := {
		bestiary = {&"naufrago": _entry(4, 2)}, counted = {seed = 7, round = 3, discovered = [&"naufrago"]},
		counted_night = {}, counted_map = {}, mappe = Maps.read({}), mare = SeaMood.read({}), achievements = {
			done = {&"alba": {seed = 7, read = true}, &"nemmeno_un_graffio": {seed = 7, read = true},
					&"prima_campana": {seed = 7, read = false}, &"niente_mura": {seed = 7, read = true},
					&"mani_pulite": {seed = 7, read = true}},
			last_heroes = [&"guardiano"] as Array[StringName], full_bars = [&"becchino"] as Array[StringName],
		},
		nemesi = Nemeses.read({}), veglia = Vigil.read({}), campagna = {vinte = {normale = {1: false}, esperto = {}}, sconfitte = {2: 1}, lette = {1: [&"prima", &"dopo"]}, finita = 8, ossa = false, dette = []},
		settings = {volume = 0.5}, tutorial_seen = true,
	}
	store.save_profile(profile)
	var untouched := _run(&"won", [&"cristallo", &"epitaffio", &"cristallo"])
	untouched.stats.damage_to_tower_by_enemy = {}
	store.append_history(untouched)
	profile.achievements.done.erase(&"nemmeno_un_graffio")
	for time in 2:
		store = SaveStore.new(temp_dir())
		var read := store.profile()
		eq(read, profile)
		eq(Achievements.record_past(read, store.history()), false, "dallo storico non arriva nulla")
		store.save_profile(read)
		eq(store.profile(), profile)
	eq(_after_round({round = LAST}, _nothing, store).has(&"mai_colpito"), true, "adesso sì")
	ok(Achievements.is_done(SaveStore.new(temp_dir()).profile(), &"mai_colpito"))


## Il Catrame ripara, ma non cancella il colpo. Usare un artefatto non è un graffio.
func test_mai_colpito_with_an_artifact() -> void:
	for hurt: bool in [true, false]:
		var use := func(c: RunController) -> void:
			c.combat.attackers_enabled = false
			var e := c.combat.spawn(&"larva", 0.0, 0.5 if hurt else 2.0)
			c.combat.step()
			eq(c.state.hp < c.state.max_hp(), hurt)
			eq(c.use_artifact(), true)
			_kill(c.combat, e)
			eq(c.state.hp, c.state.max_hp())
		var reached := _after_round({round = LAST, artifact = &"catrame" if hurt else &"campana"}, use)
		eq(&"mai_colpito" in reached, not hurt)


## Un round abbandonato non è superato.
func test_abandoned_round_is_not_passed() -> void:
	for values: Dictionary in [{round = 5, light_mode = &"stretta", hp = 1.0}, {round = LAST}]:
		var store := _store()
		var c := _in_prep(store, values)
		_ignite_empty(c)
		_dummy(c.combat, 6.0)
		c.combat.step()
		eq(c.combat.finished, false)
		c.start(9)
		eq([_announced, _done(store)], [[] as Array[StringName], []], str(values))


## Si guarda prima che il faro recuperi a fine round.
func test_filo_di_fumo() -> void:
	for case: Array in [[5.0, true], [0.5, true], [5.01, false]]:
		eq(&"filo_di_fumo" in _after_round({hp = case[0]}), case[1], str(case))
	eq(_after_round({hp = 5.0}, _lose), [])


func test_fila_indiana() -> void:
	for count: int in [4, 5]:
		var line := func(c: RunController) -> void:
			c.state.growth[&"guardiano"] = 0.99
			c.state.hero_upgrades[&"raggio_lungo"] = 2
			for i in count:
				_dummy(c.combat, 2.0 + i)
			_step_and_clear(c)
		eq(_after_round({char_order = GUARDIAN_FIRST}, line), [&"fila_indiana"] if count == 5 else [], str(count))
	# Cinque in fila, ma il raggio ne attraversa di meno.
	var short := func(c: RunController) -> void:
		for i in 5:
			_dummy(c.combat, 2.0 + i)
		_step_and_clear(c)
	eq(_after_round({char_order = GUARDIAN_FIRST}, short), [])


func test_fila_indiana_is_only_of_the_guardiano() -> void:
	Db.override("carte.doppia_pala.nemici_extra", 9)
	var many := func(c: RunController) -> void:
		c.state.char_card = &"doppia_pala"
		for i in 6:
			_dummy(c.combat, 2.0 + 0.5 * i)
		c.combat.step()
		eq(c.combat.attacks.targets().size(), 6)
		_step_and_clear(c)
	eq(_after_round({}, many), [])
	Db.reset()


func test_tutti_dentro() -> void:
	# [nemici, ordinata, riesce]
	for case: Array in [[4, true, true], [3, true, false], [4, false, false]]:
		var dig := func(c: RunController) -> void:
			c.state.hero_upgrades[&"fossa_profonda"] = 1
			for i in case[0]:
				_dummy(c.combat, 2.0 + 0.5 * i)
			c.combat.step()
			c.combat.attacks._fossa_t = 0.0
			c.combat.most_in_fossa = 0
			if case[1]:
				eq(c.give_order({kind = &"fossa", x = 1.0, y = 0.0}), true)
			_step_and_clear(c)
		eq(_after_round({}, dig), [&"tutti_dentro"] if case[2] else [], str(case))


func test_mietitura() -> void:
	var rule := Db.achievement(&"mietitura")
	# [uccisi, secondi tra il primo e l'ultimo, riesce]
	for case: Array in [
		[rule.uccisioni, rule.secondi, true], [rule.uccisioni, rule.secondi + Combat.TICK, false],
		[rule.uccisioni - 1, 1.0, false],
	]:
		var reap := func(c: RunController) -> void:
			# Un'uccisione lontana non conta.
			_kill(c.combat, _dummy(c.combat, 3.0))
			c.combat.t = 20.0
			_kill(c.combat, _dummy(c.combat, 3.0))
			c.combat.t = 20.0 + case[1]
			for i: int in case[0] - 1:
				_kill(c.combat, _dummy(c.combat, 3.0))
		eq(_after_round({}, reap), [&"mietitura"] if case[2] else [], str(case))
	# Metà alla fine di un round e metà all'inizio di quello dopo.
	var store := _store()
	var c := _in_prep(store, {})
	for i in 2:
		_fight(c, func(fight: RunController) -> void:
			for j: int in rule.uccisioni - 1:
				_kill(fight.combat, _dummy(fight.combat, 3.0)))
	eq(_announced, [])


func test_barra_colma() -> void:
	var store := _store()
	var fill := func(hero: StringName, amount: float) -> Callable:
		return func(c: RunController) -> void: c.state.growth[hero] = amount
	eq(_after_round({}, fill.call(&"becchino", 1.0), store), [])
	eq(_after_round({}, fill.call(&"veggente", 1.0), store), [])
	eq(_after_round({}, fill.call(&"guardiano", 0.999), store), [])
	eq(Achievements.progress(store.profile(), &"barra_colma"), Vector2i(2, 4))
	eq(_after_round({}, fill.call(&"guardiano", 1.0), store), [])
	var team: Array[StringName] = [&"cerusico", &"veggente", &"guardiano"]
	eq(_after_round({char_order = team}, fill.call(&"cerusico", 1.0), store), [&"barra_colma"], "in quattro partite diverse")


## Chi li aveva già con tre eroi li tiene, anche se adesso ne servono quattro.
func test_every_hero_with_three_was_enough() -> void:
	var store := _store()
	var profile := store.profile()
	for id: StringName in [&"cambio_della_guardia", &"barra_colma"]:
		profile.achievements.done[id] = {seed = 3, read = true}
	profile.achievements.last_heroes.assign(ORDER)
	profile.achievements.full_bars.assign(ORDER)
	store.save_profile(profile)
	profile = SaveStore.new(temp_dir()).profile()
	Achievements.record_past(profile, [])
	eq(profile.achievements.done.keys(), [&"cambio_della_guardia", &"barra_colma"])
	eq(_after_round({round = LAST}, _nothing, store).has(&"cambio_della_guardia"), false, "non si annuncia di nuovo")
	ok(&"cambio_della_guardia" in store.profile().achievements.done)


func test_colpo_alla_cieca() -> void:
	for case: Array in [[8.05, true], [7.95, false]]:
		var shoot := func(c: RunController) -> void:
			# Appena nato non risulta ancora illuminato, ma conta dov'è.
			_kill(c.combat, c.combat.spawn(&"naufrago", 0.0, case[0]))
		eq(_after_round({light_mode = &"larga"}, shoot), [&"colpo_alla_cieca"] if case[1] else [], str(case))


## Con il Razzo chi combatte uccide da solo oltre la luce: vale.
func test_colpo_alla_cieca_with_the_razzo() -> void:
	var shoot := func(c: RunController) -> void:
		var e := _dummy(c.combat, c.combat.light + 1.0)
		e.hp = 1.0
		for i in 40:
			c.combat.step()
		eq(c.combat.enemies.size(), 1, "senza, al buio è al sicuro")
		eq(c.use_artifact(), true)
		while not c.combat.finished and c.combat.is_artifact_on(&"razzo"):
			c.combat.step()
	ok(&"colpo_alla_cieca" in _after_round({round = 4, artifact = &"razzo"}, shoot))


func test_bestiary_ones() -> void:
	var all := {}
	for id in Bestiary.ids():
		var last: int = Db.rules().bestiario["uccisioni_boss" if id in Db.ids(&"boss") else "uccisioni"]
		all[id] = _entry(last, last)
	all.erase(&"falena")
	all[&"soffio"].kills = 0
	var store := _store(all)
	var meet := func(c: RunController) -> void:
		var e := c.combat.spawn(&"falena", 0.0, 4.5)
		c.combat.step()
		c.combat.enemies.erase(e)
	var meet_in_dark := func(c: RunController) -> void: _kill(c.combat, c.combat.spawn(&"falena", 0.0, 12.0))
	eq(_after_round({}, meet_in_dark, store), [&"colpo_alla_cieca"], "morta al buio, nessuno l'ha vista")
	eq(Achievements.progress(store.profile(), &"conoscenza"), Vector2i(13, 14))
	eq(_after_round({}, meet, store), [&"conoscenza"])
	all[&"falena"] = _entry(15, 14)
	all[&"soffio"].kills = 2
	store.save_profile({bestiary = all, achievements = store.profile().achievements})
	eq(Achievements.progress(store.profile(), &"non_avere_paura"), Vector2i(13, 14))
	eq(_after_round({}, func(c: RunController) -> void: _kill(c.combat, _dummy(c.combat, 3.0)), store), [&"tre_nomi"])
	var last_kill := func(c: RunController) -> void: _kill(c.combat, c.combat.spawn(&"falena", 0.0, 3.0))
	eq(_after_round({}, last_kill, store), [&"non_avere_paura"])


# --- Quando si assegnano ---

## A metà combattimento, subito su disco; poi resta anche perdendo o ricominciando.
func test_awarded_during_the_fight() -> void:
	for ending: String in ["perso", "partita nuova", "app chiusa"]:
		var store := _store()
		var c := _in_prep(store, {})
		_ignite_empty(c)
		_dummy(c.combat, 3.0)
		_check_soon(c)
		eq(_announced, [])
		_kill(c.combat, c.combat.spawn(&"naufrago", 0.0, 12.0))
		_check_soon(c)
		c.check_achievements()
		_check_soon(c)
		eq(_announced, [&"colpo_alla_cieca"], "una volta sola")
		eq(_done(store), [&"colpo_alla_cieca"], "già su disco")
		eq(store.profile().bestiary, {}, "il bestiario aspetta la fine")
		match ending:
			"perso":
				_lose(c)
				c.finish_combat()
			"partita nuova":
				c.start(99)
			"app chiusa":
				store = SaveStore.new(temp_dir())
		eq(_done(store), [&"colpo_alla_cieca"], ending)
		eq(_announced.size(), 1, ending)


## Interrotto dopo averne preso uno, il combattimento si rifà: nessun altro avviso, e resta uno solo.
func test_resuming_does_not_repeat() -> void:
	Db.override("obiettivi.mietitura.uccisioni", 2)
	var store := _store()
	var c := _in_prep(store, {})
	c.ignite()
	while &"mietitura" not in _announced and not c.combat.finished:
		c.combat.step()
		c.check_achievements()
	eq(_announced, [&"mietitura"])
	ok(not c.combat.finished, "a metà")
	var tick := c.combat.tick
	for saved: bool in [false, true]:
		# Senza salvare si riparte da "Accendi" e la si rifà; salvando, la rifà la ripresa.
		if saved:
			c.save_fight()
			tick = c.combat.tick
		_announced.clear()
		c = RunController.new(SaveStore.new(temp_dir()))
		c.achieved.connect(_announced.append)
		eq(c.resume(), true)
		eq(c.combat.tick, tick if saved else 0)
		while c.combat.tick <= tick:
			c.combat.step()
			c.check_achievements()
		eq(c.combat.most_kills, 2, "rifatto uguale")
		eq(_announced, [], "salvato: %s" % saved)
	_play(c)
	c.finish_combat()
	eq(_announced, [])
	eq(Achievements.of_run(store.profile(), c.state.seed), [&"mietitura"])
	Db.reset()


## Ripresa una partita, ciò che era già successo e nessuno aveva assegnato si assegna.
func test_rebuilt_fight_keeps_the_facts() -> void:
	var store := _store()
	var c := _in_prep(store, {round = 5})
	c.ignite()
	for i in 700:
		c.combat.step()
	c.save_fight()
	var facts := [c.combat.most_kills, c.combat.most_in_fossa, c.combat.killed_in_dark, c.state.stats.damage_to_tower_by_enemy.duplicate()]
	ok(facts[0] > 0, str(facts))
	c = RunController.new(SaveStore.new(temp_dir()))
	eq(c.resume(), true)
	eq([c.combat.most_kills, c.combat.most_in_fossa, c.combat.killed_in_dark, c.state.stats.damage_to_tower_by_enemy.duplicate()], facts)


## L'app muore tra il profilo e la partita: il round si rifà, l'obiettivo c'è già e la fine lo elenca.
func test_death_between_the_two_files() -> void:
	var store := DyingStore.new(temp_dir())
	var c := _in_prep(store, {round = LAST, hp = 1e5})
	c.ignite()
	_play(c)
	store.dying = true
	c.finish_combat()
	eq(c.state.phase, &"won")
	ok(&"alba" in _announced)
	var done := _done(store)
	_announced.clear()
	c = RunController.new(SaveStore.new(temp_dir()))
	c.achieved.connect(_announced.append)
	eq(c.resume(), true)
	eq(c.state.phase, &"combat", "l'ultimo round si rifà")
	_play(c)
	c.check_achievements()
	c.finish_combat()
	eq(c.state.phase, &"won")
	eq(_announced, [], "nessun avviso ripetuto")
	eq(_done(store), done)
	eq(Achievements.of_run(store.profile(), c.state.seed), done)
	eq(store.history().size(), 1)


## Le impostazioni cambiate in pausa non si perdono con un obiettivo preso dopo.
func test_other_parts_of_the_profile_stay() -> void:
	var store := _store()
	var c := _in_prep(store, {})
	_ignite_empty(c)
	_dummy(c.combat, 3.0)
	_check_soon(c)
	var profile := store.profile()
	profile.settings = {volume = 0.25}
	profile.tutorial_seen = true
	store.save_profile(profile)
	_kill(c.combat, c.combat.spawn(&"naufrago", 0.0, 12.0))
	_check_soon(c)
	eq(_done(store), [&"colpo_alla_cieca"])
	eq([store.profile().settings, store.profile().tutorial_seen], [{volume = 0.25}, true])


func test_only_those_of_this_run() -> void:
	var store := _store()
	_after_round({round = 5}, _nothing, store)
	var c := _in_prep(store, {round = LAST}, 77)
	_fight(c)
	var mine := Achievements.of_run(store.profile(), 77)
	ok(&"alba" in mine and &"prima_campana" not in mine, str(mine))


func test_without_store() -> void:
	var c := _in_prep(null, {round = LAST})
	_ignite_empty(c)
	c.combat.step()
	c.check_achievements()
	eq(c.finish_combat(), true)
	eq(_announced, [])


func test_news_until_the_next_opening() -> void:
	var store := _store()
	_after_round({round = 5}, _nothing, store)
	var profile := store.profile()
	eq(Achievements.is_new(profile, &"prima_campana"), true)
	eq(Achievements.is_new(profile, &"alba"), false)
	eq(Achievements.mark_read(profile), true)
	eq(Achievements.is_new(profile, &"prima_campana"), false)
	eq(Achievements.mark_read(profile), false, "niente da segnare")


## Un eroe o un boss in più allunga l'elenco, ma chi l'aveva completato non perde nulla.
func test_done_stays_done() -> void:
	var profile := _store().profile()
	profile.achievements.done[&"tre_nomi"] = {seed = 1, read = true}
	profile.bestiary = {&"banco": _entry(1, 1)}
	eq(Achievements.progress(profile, &"tre_nomi"), Vector2i(1, 3))
	eq(Achievements.is_done(profile, &"tre_nomi"), true)
	eq(Achievements.done_count(profile), 1)


# --- Il passato ---

func test_from_the_bestiary() -> void:
	var profile := _store().profile()
	eq(Achievements.record_past(profile, []), false)
	for id in Bestiary.ids():
		profile.bestiary[id] = _entry(2, 2)
	eq(Achievements.record_past(profile, []), true)
	eq(profile.achievements.done.keys(), [&"tre_nomi", &"conoscenza"])
	eq(Achievements.is_new(profile, &"conoscenza"), true, "nella pagina è nuovo")
	eq(Achievements.record_past(profile, []), false, "una volta sola")


func test_from_the_history() -> void:
	# [voce, obiettivi]
	for case: Array in [
		[_run(&"lost", [&"debito"]), []],
		[_run(&"lost", [&"debito", &"epitaffio"]), [&"prima_campana"]],
		[_run(&"won", [&"debito", &"epitaffio", &"cristallo"], [&"mura"]), [&"prima_campana", &"alba"]],
		[_run(&"won", [&"cristallo", &"epitaffio", &"cristallo"], [&"mura"]), [&"prima_campana", &"alba", &"mani_pulite"]],
		[_run(&"won", [&"debito", &"olio_nero", &"notte_corta"], [&"lente"]),
				[&"prima_campana", &"alba", &"tre_firme", &"niente_mura"]],
	]:
		var profile := _store().profile()
		eq(Achievements.record_past(profile, [case[0]]), not case[1].is_empty())
		eq(profile.achievements.done.keys(), case[1], str(case[0]))
	var wins: Array = []
	for hero in Db.ids(&"personaggi"):
		wins.append(_run(&"won", [&"debito", &"epitaffio", &"cristallo"], [&"mura"], [ORDER[0], ORDER[1], hero]))
	var profile := _store().profile()
	Achievements.record_past(profile, wins.slice(0, 3))
	ok(&"cambio_della_guardia" not in profile.achievements.done)
	Achievements.record_past(profile, wins)
	ok(&"cambio_della_guardia" in profile.achievements.done)
	# Le luci di una partita si conoscono solo se sono annotate tutte.
	wins[0].lights = _lights(LAST, &"media")
	profile = _store().profile()
	Achievements.record_past(profile, wins.slice(0, 1))
	ok(&"mai_troppa_luce" in profile.achievements.done)


func test_damaged_history() -> void:
	var good := _run(&"won", [&"cristallo", &"epitaffio", &"cristallo"])
	var broken: Array = [3, null, {}, {number = 1}]
	for change: Array in [
		["outcome", 4], ["order", []], ["order", [3]], ["order", [&"asso"]], ["order", "tre"], ["cards", null],
		["cards", [&"carta_tolta", &"epitaffio", &"cristallo"]], ["cards", [1]], ["stats", []], ["stats", {}],
		["stats", {upgrades_bought = 2}],
	]:
		var entry := good.duplicate(true)
		entry[change[0]] = change[1]
		broken.append(entry)
	for entry: Variant in broken:
		var profile := _store().profile()
		eq(Achievements.record_past(profile, [entry]), false, str(entry))
	for lights: Variant in [3, [], _lights(LAST - 1, &"media"), range(LAST - 1)]:
		var entry := good.duplicate(true)
		entry.lights = lights
		var profile := _store().profile()
		Achievements.record_past(profile, [entry])
		ok(&"mai_troppa_luce" not in profile.achievements.done, str(lights))


func test_damaged_profile() -> void:
	var store := _store()
	var empty := {done = {}, last_heroes = [] as Array[StringName], full_bars = [] as Array[StringName]}
	for value: Variant in [3, [], null, {}, {done = []}, {done = {&"asso": {seed = 1, read = true}}}, {done = {3: 4}},
			{done = {&"alba": true}}, {done = {&"alba": {seed = 1}}}, {done = {&"alba": {seed = "1", read = true}}},
			{last_heroes = [3, &"asso"], full_bars = "tutte"}, {full_bars = PackedInt32Array([1])},
			{full_bars = [1] as Array[int]}]:
		store.save_profile({bestiary = {&"larva": _entry(1, 1)}, achievements = value})
		eq(store.profile().achievements, empty, str(value))
		eq(store.profile().bestiary, {&"larva": _entry(1, 1)})
	# Una voce guasta non porta via le altre.
	store.save_profile({achievements = {done = {&"alba": {seed = 4, read = true}, &"asso": 3}, last_heroes = [&"guardiano", 5]}})
	eq(store.profile().achievements, {done = {&"alba": {seed = 4, read = true}},
			last_heroes = [&"guardiano"] as Array[StringName], full_bars = [] as Array[StringName]})


## Partite vere della 0.3 e della 0.4 a metà combattimento: continuano fino in fondo, ma le luci dei primi round
## non si conoscono.
func test_older_runs_go_on() -> void:
	for name: String in ["versione_2_combattimento", "versione_2_combattimento_0_4"]:
		var store := _store()
		FileAccess.open(temp_dir().path_join(SaveStore.RUN_FILE), FileAccess.WRITE) \
				.store_buffer(FileAccess.get_file_as_bytes("res://tests/salvataggi/%s.dat" % name))
		var c := RunController.new(store)
		c.achieved.connect(_announced.append)
		eq(c.resume(), true, "%s %s" % [name, store.last_error])
		eq([c.state.phase, c.state.round, c.state.lights_used], [&"combat", 10, []], name)
		while c.state.phase not in [&"won", &"lost"]:
			match c.state.phase:
				&"card":
					c.choose_card(c.state.offered[0])
				&"prep":
					if not c.state.offered_artifacts.is_empty():
						c.choose_artifact(c.state.offered_artifacts[0])
					c.set_light(&"media")
					eq(c.state.lights_used.size(), c.state.round - 10)
					eq(SaveStore.new(temp_dir()).load_run(), c.state.to_dict(), "si salva e si rilegge")
					c.ignite()
				&"combat":
					c.state.hp = 1e5
					_play(c)
					c.finish_combat()
		eq(c.state.phase, &"won", name)
		ok(&"alba" in _announced and &"prima_campana" in _announced, str(_announced))
		ok(&"mai_troppa_luce" not in _announced, name)
		_announced.clear()


func test_impossible_lights() -> void:
	var good := RunState.new_run(1)
	good.phase = &"order"
	for lights: Array in [[&"media"], [&"buio"]]:
		var store := _store()
		var data := good.to_dict()
		data.lights_used = Array(lights, TYPE_STRING_NAME, &"", null)
		store.save_run(data)
		eq(store.load_run(), {}, str(lights))
		eq(store.last_error, "lights_used: valore impossibile")


# --- Attrezzi ---

## Un round vuoto già acceso con questi valori di partenza, `during` ci fa succedere qualcosa e poi finisce
## da solo. Restituisce gli obiettivi arrivati.
func _after_round(values: Dictionary, during := _nothing, store := _store()) -> Array[StringName]:
	_fight(_in_prep(store, values), during)
	var done := _done(store)
	ok(_announced.all(func(id: StringName) -> bool: return id in done), "scritti nel profilo")
	return _announced.duplicate()


func _fight(c: RunController, during := _nothing) -> void:
	_ignite_empty(c)
	during.call(c)
	c.combat.step()
	ok(c.combat.finished, "il round finisce")
	eq(c.finish_combat(), true)


func _ignite_empty(c: RunController) -> void:
	eq(c.ignite(), true)
	c.combat._queue.clear()


## Fa passare il tempo tra un controllo e l'altro, e controlla.
func _check_soon(c: RunController) -> void:
	for i in RunController.CHECK_TICKS:
		c.combat.step()
	c.check_achievements()


func _nothing(_c: RunController) -> void:
	pass


func _lose(c: RunController) -> void:
	c.state.hp = 0.0
	c.combat.finished = true


## Un passo, e poi il campo si svuota: chi è rimasto non è stato ucciso.
func _step_and_clear(c: RunController) -> void:
	c.combat.step()
	c.combat.enemies.clear()


func _kill(c: Combat, e: Enemy) -> void:
	c.damage(e, HUGE_HP * 10.0, c.state.active())


## Uno che non muore e non si muove.
func _dummy(c: Combat, r: float) -> Enemy:
	var e := c.spawn(&"naufrago", 0.0, r)
	e.hp = HUGE_HP
	e.max_hp = HUGE_HP
	e.stun_t = 1e3
	return e


@warning_ignore("shadowed_global_identifier")
func _in_prep(store: SaveStore, values: Dictionary, seed := 4) -> RunController:
	_announced.clear()
	var c := RunController.new(store)
	c.start(seed)
	c.choose_order(ORDER)
	c.choose_card(c.state.offered[0])
	c.state.char_card = &""
	c.state.light_mode = &"media"
	c.state.boss_order = without_wreck(c.state)
	for field: String in values:
		c.state.set(field, values[field])
	c.achieved.connect(_announced.append)
	return c


func _play(c: RunController) -> void:
	while not c.combat.finished:
		c.combat.step()


## Un profilo da capo, con questo bestiario.
func _store(bestiary := {}) -> SaveStore:
	var store := SaveStore.new(temp_dir())
	store.clear_run()
	store.save_profile({bestiary = bestiary})
	return store


func _done(store: SaveStore) -> Array:
	return Achievements.ids().filter(func(id: StringName) -> bool: return Achievements.is_done(store.profile(), id))


func _entry(seen: int, kills: int) -> Dictionary:
	return {seen = seen, kills = kills, read = 0}


func _lights(count: int, mode: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	result.resize(count)
	result.fill(mode)
	return result


## Una voce dello storico come la scriveva la 0.4.
func _run(outcome: StringName, cards: Array, bought: Array = [], order: Array = ORDER) -> Dictionary:
	return {outcome = outcome, order = order, cards = cards, stats = {upgrades_bought = bought}}
