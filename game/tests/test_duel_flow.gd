extends TestCase
## La cornice dei duelli: quando arriva una Nemesi, come comincia e finisce, cosa resta nella partita e nel profilo.
## Che cosa fa ognuna sta nei suoi test: qui si vince e si perde subito, togliendo la salute a lei o al faro.

const ORDER: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
const HERE := 0.0
const NEVER := 0.999


## Tutto ciò che il gioco scrive, avvisi compresi. Può essere chiamato da altri thread.
class Listener extends Logger:
	var lines: Array[String] = []
	var _mutex := Mutex.new()

	func _log_message(message: String, _error: bool) -> void:
		_add(message)

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String,
			_editor_notify: bool, _type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		_add(code + rationale)

	func _add(text: String) -> void:
		_mutex.lock()
		lines.append(text)
		_mutex.unlock()


## Una partita libera in preparazione al round dato. `rolls`: i numeri estratti, uno per blocco.
func _in_prep(number: int, store: SaveStore, rolls := [HERE, HERE, HERE], team := ORDER) -> RunController:
	var c := RunController.new(store)
	c.start(4)
	c.choose_order(team)
	c.choose_card(c.state.offered[0])
	var s := c.state
	s.char_card = &""
	s.boss_order = without_wreck(s)
	s.round = number
	s.nemeses.rolls = rolls.duplicate()
	for id: StringName in s.upgrades:
		s.upgrades[id] = 1
	s.oil = 200
	return c


## Si combatte davvero fino alla fine del round, con un faro che non cade.
func _to_the_end(c: RunController) -> void:
	c.state.hp = 1e5
	while not c.combat.finished:
		c.combat.step()
	c.state.hp = minf(c.state.hp, c.state.max_hp())


## Il duello appena cominciato, con il resto del round già finito.
func _in_duel(number: int, store: SaveStore, rolls := [HERE, HERE, HERE], team := ORDER) -> RunController:
	var c := _in_prep(number, store, rolls, team)
	c.ignite()
	_to_the_end(c)
	eq(c.finish_combat(), true)
	ok(c.combat is Duel, "comincia il duello")
	return c


## Una Nemesi che non cade e non fa male: il duello dura finché non decide la marea.
func _make_harmless() -> void:
	Db.override("nemesi.risepolto.momenti", 1e9)
	Db.override("nemesi.risepolto.colpo", 0.0)
	Db.override("nemesi.risepolto.colpo_prima", 0.0)


func _open_eyes(c: RunController) -> void:
	while not (c.combat as Duel).is_open():
		c.combat.step()


func _win(c: RunController) -> void:
	_open_eyes(c)
	c.combat.main.hp = 0.0
	c.combat.step()
	eq([c.combat.finished, c.combat.won], [true, true])


func _lose(c: RunController) -> void:
	_open_eyes(c)
	(c.combat as Duel).hit_tower(c.combat.main, 2.0)
	c.combat.step()
	eq([c.combat.finished, (c.combat as Duel).lost], [true, true])


func _store() -> SaveStore:
	return SaveStore.new(temp_dir())


func _resumed() -> RunController:
	var store := _store()
	var c := RunController.new(store)
	eq(c.resume(), true, store.last_error)
	return c


func _bytes(file: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(temp_dir().path_join(file))


func _put_back(file: String, bytes: PackedByteArray) -> void:
	FileAccess.open(temp_dir().path_join(file), FileAccess.WRITE).store_buffer(bytes)


func _clean() -> void:
	for file in DirAccess.get_files_at(temp_dir()):
		DirAccess.remove_absolute(temp_dir().path_join(file))


# --- Quando arriva ---

## I tre numeri si estraggono all'inizio e si salvano. Le notti e chi non salva non ne hanno.
func test_rolls() -> void:
	var c := RunController.new(_store())
	c.start(11)
	var rolls: Array = c.state.nemeses.rolls.duplicate()
	eq(rolls.size(), 3)
	ok(rolls.all(func(roll: Variant) -> bool: return roll is float and roll >= 0.0 and roll <= 1.0))
	eq(_resumed().state.nemeses.rolls, rolls)
	c.start(12)
	ok(c.state.nemeses.rolls != rolls, "un altro seme")
	c.start(11, 1)
	eq(c.state.nemeses, Nemeses.empty_run(), "notte")
	c = RunController.new()
	c.start(11)
	eq(c.state.nemeses, Nemeses.empty_run(), "senza salvataggi")


func test_chance() -> void:
	var c := _in_prep(5, _store())
	near(Nemeses.chance(c.state, &"risepolto"), 0.01)
	c.state.nemeses.bosses = 7
	near(Nemeses.chance(c.state, &"risepolto"), 0.017)
	c.state.nemeses.rematch = [&"risepolto"] as Array[StringName]
	near(Nemeses.chance(c.state, &"risepolto"), 0.15)
	near(Nemeses.chance(c.state, &"lungo"), 0.017, 0.001, "la rivincita è di una sola")
	c.state.nemeses.bosses = 200
	near(Nemeses.chance(c.state, &"risepolto"), 0.21, 0.001, "vale la più alta")


## Nei round con il boss, quella di chi combatte, e una volta per partita.
func test_when_it_comes() -> void:
	for number in range(1, 16):
		var c := _in_prep(number, _store())
		c.ignite()
		eq(Nemeses.is_coming(c.state), number % 5 == 0, "round %d" % number)
	for case: Array in [[[0.0099, NEVER, NEVER], 5, true], [[0.0101, HERE, HERE], 5, false], [[HERE, NEVER, NEVER], 10, false],
			[[NEVER, HERE, NEVER], 10, true], [[NEVER, NEVER, HERE], 15, true]]:
		var c := _in_prep(case[1], _store(), case[0])
		c.ignite()
		eq(Nemeses.is_coming(c.state), case[2], str(case))
	var c := _in_prep(10, _store())
	c.state.nemeses.round = 5
	c.ignite()
	eq(Nemeses.is_coming(c.state), false, "una sola per partita")
	_clean()
	for hero in Db.first_heroes():
		var team: Array[StringName] = [hero]
		team.append_array(Db.ids(&"personaggi").filter(func(id: StringName) -> bool: return id != hero).slice(0, 2))
		eq(_in_duel(5, _store(), [HERE, HERE, HERE], team).state.duel, Db.nemesis_of(hero))


## Anche il Pescatore, che c'è solo a campagna finita, ha la sua Nemesi: arriva al posto del boss, e poi si va avanti.
func test_the_last_hero_has_his_own() -> void:
	for place in 3:
		_clean()
		var store := _store()
		var profile := store.profile()
		for night in range(1, Nights.total() + 1):
			profile.campagna.vinte[Campaign.NORMAL][night] = false
		store.save_profile(profile)
		var team: Array[StringName] = [&"becchino", &"veggente"]
		team.insert(place, &"pescatore")
		var number: int = 5 * (place + 1)
		var c := _in_prep(number, store, [HERE, HERE, HERE], team)
		eq([c.state.active(), c.state.nemeses.rolls.size()], [&"pescatore", 3])
		c.ignite()
		eq([Nemeses.is_coming(c.state), RoundGen.generate(c.state).bosses.size()], [true, 0], "round %d" % number)
		_to_the_end(c)
		c.finish_combat()
		eq([c.combat is Duel, c.state.duel], [true, &"sfuggita"])
		c.combat.finished = true
		c.combat.won = true
		c.finish_combat()
		ok(c.state.phase == &"won" if number == 15 else c.state.round == number + 1, "round %d: %s" % [number, c.state.phase])
		if number < 15:
			eq(_resumed().state.to_dict(), c.state.to_dict())


## Prima si vedono gli occhi del boss atteso. Poi arrivano gli stessi nemici di sempre, senza di lui.
func test_the_boss_is_missing() -> void:
	for number: int in [5, 10, 15]:
		var c := _in_prep(number, _store())
		var usual := _in_prep(number, _store(), [NEVER, NEVER, NEVER])
		eq(RoundGen.preview(c.state), RoundGen.preview(usual.state))
		eq(RoundGen.preview(c.state).bosses.size(), 1)
		c.ignite()
		usual.ignite()
		var expected := RoundGen.generate(usual.state)
		eq(expected.bosses.size(), 1)
		expected.bosses.clear()
		eq(RoundGen.generate(c.state), expected)


## Deciso ad "Accendi", resta anche se poi le probabilità cambiano.
func test_the_decision_stays() -> void:
	var c := _in_prep(5, _store(), [0.005, NEVER, NEVER])
	c.ignite()
	for i in 200:
		c.combat.step()
	c.save_fight()
	Db.override("nemesi.regole.probabilita", 0)
	var again := _resumed()
	eq([Nemeses.is_coming(again.state), again.combat.tick], [true, 200])
	Db.reset()
	c = _in_prep(5, _store(), [0.5, NEVER, NEVER])
	c.ignite()
	c.save_fight()
	Db.override("nemesi.regole.probabilita", 1)
	eq(Nemeses.is_coming(_resumed().state), false)
	Db.reset()


## Con un salvataggio e senza Nemesi la partita è quella che si gioca senza salvare.
func test_nothing_changes_without() -> void:
	Db.override("nemesi.regole.probabilita", 0)
	Db.override("nemesi.regole.aumento", 0)
	var ends: Array = []
	for store: SaveStore in [_store(), null]:
		var c := RunController.new(store)
		c.start(6)
		c.choose_order(ORDER)
		var trace: Array = []
		while c.state.phase not in [&"won", &"lost"]:
			if c.state.phase == &"card":
				c.choose_card(c.state.offered[0])
			c.choose_artifact(&"")
			c.state.hp = 1e5
			c.ignite()
			while not c.combat.finished:
				c.combat.step()
			trace.append([c.combat.tick, c.combat.events.map(func(e: Dictionary) -> Array: return [e.type, e.uid, e.get("amount", 0.0)]).hash()])
			c.finish_combat()
		eq(trace.size(), 15)
		c.state.nemeses = Nemeses.empty_run()
		ends.append([trace, c.state.to_dict()])
	eq(ends[0], ends[1])
	Db.reset()


## Dalla preparazione agli occhi aperti non si scrive niente, nemmeno un avviso: chi lancia il gioco da un terminale
## se ne accorgerebbe.
func test_nothing_announces_it() -> void:
	var c := _in_prep(5, _store())
	var listener := Listener.new()
	OS.add_logger(listener)
	c.ignite()
	c.state.hp = 1e5
	while not c.combat.finished:
		c.combat.step()
		c.check_achievements()
	c.state.hp = c.state.max_hp()
	c.finish_combat()
	while not c.combat.is_open():
		c.combat.step()
		c.check_achievements()
	OS.remove_logger(listener)
	eq(c.combat is Duel, true)
	eq(listener.lines, [])


# --- La probabilità ---

## Sale di un decimo di punto a ogni boss, vinto o perso, nel profilo e nella partita. Una volta sola a round.
func test_every_boss_counts_once() -> void:
	var c := _in_prep(5, _store(), [NEVER, NEVER, NEVER])
	c.ignite()
	var before := _bytes(SaveStore.RUN_FILE)
	_to_the_end(c)
	c.finish_combat()
	eq([c.state.nemeses.bosses, _store().profile().nemesi.bosses], [1, 1])
	# L'app si è chiusa dopo il profilo e prima della partita: il round si rifà.
	_put_back(SaveStore.RUN_FILE, before)
	c = _resumed()
	_to_the_end(c)
	c.finish_combat()
	eq([c.state.nemeses.bosses, _store().profile().nemesi.bosses], [1, 1])
	c.state.round = 10
	c.state.phase = &"prep"
	c.ignite()
	c.state.hp = 0.0
	c.combat.step()
	c.finish_combat()
	eq([c.state.phase, _store().profile().nemesi.bosses], [&"lost", 2], "anche perdendo")
	# Altre partite con lo stesso seme si contano da capo, anche allo stesso round.
	for before_it: int in [2, 3]:
		c = _in_prep(5, _store(), [NEVER, NEVER, NEVER])
		eq(c.state.nemeses.bosses, before_it, "copiati dal profilo")
		c.ignite()
		_to_the_end(c)
		c.finish_combat()
		eq(_store().profile().nemesi.bosses, before_it + 1)


## Gli altri round, le notti e un round con la Nemesi perso prima di vederla non contano.
func test_what_does_not_count() -> void:
	var c := _in_prep(4, _store())
	c.ignite()
	_to_the_end(c)
	c.finish_combat()
	eq(_store().profile().nemesi, Nemeses.read({}))
	c = _in_prep(5, _store())
	c.ignite()
	c.state.hp = 0.0
	c.combat.step()
	c.finish_combat()
	eq([c.state.phase, c.combat], [&"lost", null], "chi cade prima ha perso come sempre")
	eq(_store().profile().nemesi, Nemeses.read({}))
	c = RunController.new(_store())
	c.start(3, 1)
	if c.state.phase == &"order":
		c.choose_order(Array(Nights.teams(1)[0], TYPE_STRING_NAME, "", null))
	c.choose_card(c.state.offered[0])
	c.state.round = 5
	c.ignite()
	_to_the_end(c)
	c.finish_combat()
	eq(_store().profile().nemesi, Nemeses.read({}), "notte")


# --- Il duello ---

## Il round non finisce: niente olio, niente riparazione, stesso round. Il conto dei nemici è già nel profilo.
func test_the_duel_begins() -> void:
	var c := _in_prep(5, _store())
	c.state.standing_order = {}
	c.ignite()
	c.give_order({kind = &"fossa", x = 0.0, y = 0.0})
	_to_the_end(c)
	c.state.hp = 30.0
	var tally := c.combat.tally
	var before := [c.state.oil, c.state.eyes]
	var changes := [0]
	c.changed.connect(func() -> void: changes[0] += 1)
	c.finish_combat()
	eq(changes[0], 1)
	eq([c.state.phase, c.state.round, c.state.duel, c.state.hp], [&"combat", 5, &"risepolto", 30.0])
	eq([c.state.oil, c.state.eyes], before)
	eq([c.state.standing_order, c.state.lights_used], [{}, []])
	eq([c.combat.tick, c.finish_combat()], [0, false])
	var profile := _store().profile()
	for id: StringName in tally:
		eq(profile.bestiary[id].kills, tally[id].kills, id)
	eq(profile.nemesi, Nemeses.read({}), "finché gli occhi sono chiusi non si sa niente")


## Finché gli occhi sono chiusi la luce è quella scelta e nessun ordine vale.
func test_the_silence() -> void:
	var c := _in_prep(5, _store())
	c.set_light(&"stretta")
	c.ignite()
	_to_the_end(c)
	c.finish_combat()
	near(c.combat.light, c.state.light)
	c.combat.step()
	near(c.combat.light, c.state.light)
	eq(c.give_order({kind = &"fossa", x = 0.0, y = 0.0}), false)
	eq(c.buy(&"sale", 1), true)
	_open_eyes(c)
	near(c.combat.light, 8.0)
	eq(c.give_order({kind = &"fossa", x = 0.0, y = 0.0}), true)


func test_winning() -> void:
	var c := _in_duel(5, _store())
	c.state.hp = 40.0
	c.state.eyes = 3
	c.state.debt_rounds = 2
	var oil := c.state.oil
	_win(c)
	c.finish_combat()
	eq([c.state.phase, c.state.round, c.state.duel, c.combat], [&"card", 6, &"", null])
	eq(c.state.oil, oil + 30, "come un boss: anche con il Debito")
	eq(c.state.eyes, 13)
	near(c.state.hp, 40.0 + 2.0 + 7.0)
	eq(c.state.lights_used, [c.state.light_mode])
	var known: Dictionary = _store().profile().nemesi
	eq([known.met, known.beaten, known.rematch, known.bosses], [[&"risepolto"], [&"risepolto"], [], 0])
	eq(_resumed().state.to_dict(), c.state.to_dict())


## Il faro riparte da un quarto, poi si ripara come a ogni fine round. Da lei non si riceve niente.
func test_losing() -> void:
	var c := _in_duel(5, _store())
	var before := [c.state.oil, c.state.eyes]
	_lose(c)
	c.finish_combat()
	eq([c.state.phase, c.state.round, c.state.duel, c.combat], [&"card", 6, &"", null])
	near(c.state.hp, 0.25 * c.state.max_hp() + 2.0 + 7.0)
	eq([c.state.oil, c.state.eyes], [before[0] + 15 + 6, before[1]])
	var known: Dictionary = _store().profile().nemesi
	eq([known.met, known.beaten, known.rematch, known.bosses], [[&"risepolto"], [], [&"risepolto"], 0])
	# Con i suoi colpi nelle statistiche la partita si riapre.
	ok(c.state.stats.damage_to_tower_by_enemy[&"risepolto"] > 0.0)
	eq(_resumed().state.to_dict(), c.state.to_dict())
	# Poi la si batte: la rivincita finisce.
	c = _in_duel(5, _store())
	eq(c.state.nemeses.rematch, [&"risepolto"])
	_win(c)
	c.finish_combat()
	known = _store().profile().nemesi
	eq([known.beaten, known.rematch], [[&"risepolto"], []])


## Dopo una Nemesi il resto della partita è normale, e i boss tornano a contare.
func test_after_it() -> void:
	var store := _store()
	var profile := store.profile()
	profile.nemesi.bosses = 9
	store.save_profile(profile)
	var c := _in_duel(5, store)
	_win(c)
	c.finish_combat()
	eq(store.profile().nemesi.bosses, 0)
	c.choose_card(c.state.offered[0])
	c.state.round = 10
	c.ignite()
	eq([c.combat is Duel, Nemeses.is_coming(c.state), RoundGen.generate(c.state).bosses.size()], [false, false, 1])
	_to_the_end(c)
	c.finish_combat()
	eq([c.state.round, store.profile().nemesi.bosses], [11, 1])


func test_the_tide_decides() -> void:
	_make_harmless()
	var c := _in_duel(5, _store())
	while not c.combat.finished:
		c.combat.step()
	ok(c.combat.t > 90.0)
	eq(c.finish_combat(), true)
	eq([c.state.phase, c.state.round], [&"card", 6])
	Db.reset()


## Al round 15 la partita è vinta anche se vince lei.
func test_last_round() -> void:
	for lost: bool in [true, false]:
		_clean()
		var store := _store()
		var c := _in_duel(15, store)
		eq(c.state.phase, &"combat")
		eq(store.history(), [])
		if lost:
			_lose(c)
		else:
			_win(c)
		c.finish_combat()
		eq([c.state.phase, c.state.round, c.state.duel], [&"won", 15, &""])
		eq([store.load_run(), store.history().size(), store.history()[0].outcome], [{}, 1, &"won"])
		ok(Achievements.is_done(store.profile(), &"alba"))
		eq(store.profile().nemesi.beaten.is_empty(), lost)


# --- Gli obiettivi ---

func test_achievements() -> void:
	for case: Array in [[&"stretta", true, false], [&"stretta", false, true], [&"media", false, false]]:
		_clean()
		var c := _in_prep(5, _store())
		c.set_light(case[0])
		c.ignite()
		_to_the_end(c)
		c.finish_combat()
		eq(Achievements.is_done(_store().profile(), &"lume_di_candela"), false, "non prima del duello")
		if case[1]:
			_lose(c)
		else:
			_win(c)
		c.finish_combat()
		var profile := _store().profile()
		eq(Achievements.is_done(profile, &"lume_di_candela"), case[2], str(case))
		eq(Achievements.is_done(profile, &"filo_di_fumo"), false, "si guarda la salute dopo che è tornata")
		eq(Achievements.is_done(profile, &"tre_nomi"), false)


## Nemmeno un graffio guarda i colpi dei nemici, non i suoi.
func test_not_a_scratch() -> void:
	for scratched: bool in [false, true]:
		_clean()
		var c := _in_duel(15, _store())
		c.state.stats.damage_to_tower_by_enemy = {&"larva": 1.0} if scratched else {}
		_lose(c)
		ok(&"lungo" in c.state.stats.damage_to_tower_by_enemy)
		c.finish_combat()
		eq(Achievements.is_done(_store().profile(), &"mai_colpito"), not scratched)


# --- L'app chiusa in qualunque momento ---

## Nel silenzio, a occhi appena aperti e a metà si riprende dallo stesso passo, con acquisti e ordini.
func test_resuming_the_duel() -> void:
	var c := _in_duel(5, _store())
	for tick: int in [0, 30, 59, 60, 61, 140, 300]:
		while c.combat.tick < tick:
			c.combat.step()
			c.check_achievements()
			if c.combat.tick == 80:
				eq(c.give_order({kind = &"fossa", x = 1.0, y = 1.0}), true)
			if c.combat.tick == 100:
				eq(c.buy(&"mura", 1), true)
		c.save_fight()
		var again := _resumed()
		eq([again.combat is Duel, again.combat.tick, again.state.to_dict()], [true, tick, c.state.to_dict()], "passo %d" % tick)
		eq([again.combat.is_open(), again.combat.t, again.combat.light], [c.combat.is_open(), c.combat.t, c.combat.light])
		eq(again.combat.enemies.map(func(e: Enemy) -> Array: return [e.uid, e.hp, e.r, e.angle]),
				c.combat.enemies.map(func(e: Enemy) -> Array: return [e.uid, e.hp, e.r, e.angle]))
		c = again


## Aperti gli occhi si salva da soli: chi chiude senza preavviso li ritrova aperti, e lei risulta incontrata.
func test_open_eyes_are_saved() -> void:
	var c := _in_duel(5, _store())
	for i in 59:
		c.combat.step()
		c.check_achievements()
	eq([_resumed().combat.tick, _store().profile().nemesi.met], [0, []])
	for i in RunController.CHECK_TICKS:
		c.combat.step()
		c.check_achievements()
	ok(_resumed().combat.is_open())
	eq([_store().profile().nemesi.met, _store().profile().nemesi.beaten], [[&"risepolto"], []])


## Tra una scrittura e l'altra può restare il profilo nuovo con la partita vecchia: niente si perde e niente raddoppia.
func test_closed_between_two_writes() -> void:
	for lost: bool in [false, true]:
		for number: int in [5, 15]:
			_clean()
			var label := "round %d, %s" % [number, "persa" if lost else "vinta"]
			var c := _in_prep(number, _store())
			var id := Db.nemesis_of(c.state.active())
			c.ignite()
			var fighting := _bytes(SaveStore.RUN_FILE)
			_to_the_end(c)
			var oil := c.state.oil
			c.finish_combat()
			var bestiary: Dictionary = _store().profile().bestiary
			var dueling := _bytes(SaveStore.RUN_FILE)
			# Il duello comincia, ma la partita su disco è ancora al round.
			_put_back(SaveStore.RUN_FILE, fighting)
			c = _resumed()
			eq([c.combat is Duel, Nemeses.is_coming(c.state)], [false, true], label)
			_to_the_end(c)
			c.finish_combat()
			eq([c.combat is Duel, c.state.oil, _store().profile().bestiary], [true, oil, bestiary], label)
			for time in 2:
				if lost:
					_lose(c)
				else:
					_win(c)
				c.finish_combat()
				var known: Dictionary = _store().profile().nemesi
				eq([known.met, known.beaten, known.rematch, known.bosses, _store().profile().bestiary],
						[[id], [] if lost else [id], [id] if lost else [], 0, bestiary], label)
				eq(c.state.oil, oil + (0 if lost else 30) + 15 + 6, label)
				eq(c.state.lights_used.size(), 1, label)
				if time == 0:
					_put_back(SaveStore.RUN_FILE, dueling)
					c = _resumed()
					ok(c.combat is Duel, label)


## Con il disco pieno, o il profilo che non si scrive, la partita vinta al round 15 resta: si rifà il duello.
func test_profile_not_written() -> void:
	var c := _in_duel(15, _store())
	_win(c)
	var temp := temp_dir().path_join(SaveStore.PROFILE_FILE + SaveStore.TEMP_SUFFIX)
	DirAccess.make_dir_absolute(temp)
	expect_error(SaveStore.PROFILE_FILE)
	c.finish_combat()
	DirAccess.remove_absolute(temp)
	c = _resumed()
	eq([c.combat is Duel, c.state.round], [true, 15])
	_win(c)
	c.finish_combat()
	eq([_store().load_run(), _store().history().size()], [{}, 1])


## Da qui il profilo non si scrive più, finché non si toglie con _unblock_profile(). La partita sì.
func _block_profile() -> void:
	DirAccess.make_dir_absolute(temp_dir().path_join(SaveStore.PROFILE_FILE + SaveStore.TEMP_SUFFIX))
	expect_error(SaveStore.PROFILE_FILE)


func _unblock_profile() -> void:
	DirAccess.remove_absolute(temp_dir().path_join(SaveStore.PROFILE_FILE + SaveStore.TEMP_SUFFIX))


## Se l'esito non si è potuto scrivere lo tiene la partita, e arriva nel profilo con il round dopo. Una volta sola.
func test_outcome_not_written() -> void:
	for case: Array in [[5, false], [10, false], [5, true]]:
		_clean()
		var label := str(case)
		var c := _in_duel(case[0], _store(), [HERE if case[0] == 5 else NEVER, HERE, HERE])
		var id := c.state.duel
		if case[1]:
			_lose(c)
		else:
			_win(c)
		_block_profile()
		c.finish_combat()
		eq(_store().profile().nemesi, Nemeses.read({}), label)
		_unblock_profile()
		c = _resumed()
		c.choose_card(c.state.offered[0])
		# Al round dopo con il boss: quello conta anche se il round si rifà.
		c.state.round = case[0] + 5
		c.ignite()
		var fighting := _bytes(SaveStore.RUN_FILE)
		for time in 2:
			_to_the_end(c)
			c.finish_combat()
			var known: Dictionary = _store().profile().nemesi
			eq([known.met, known.beaten, known.rematch, known.bosses],
					[[id], [] if case[1] else [id], [id] if case[1] else [], 1], label)
			eq(c.state.nemeses.outcome, &"", label)
			_put_back(SaveStore.RUN_FILE, fighting)
			c = _resumed()


## Chi comincia un'altra partita prima del round dopo non perde l'esito, e la rivincita vale già in quella.
func test_outcome_not_written_and_abandoned() -> void:
	for on_disk: bool in [false, true]:
		_clean()
		var c := _in_duel(5, _store())
		_lose(c)
		_block_profile()
		c.finish_combat()
		_unblock_profile()
		if on_disk:
			c = RunController.new(_store())
		c.start(9)
		eq(_store().profile().nemesi.rematch, [&"risepolto"])
		eq([c.state.nemeses.rematch, c.state.nemeses.outcome], [[&"risepolto"], &""])


## Se il conto del round non si è potuto scrivere quando comincia il duello, arriva con la fine del duello o dopo.
func test_tally_not_written() -> void:
	for case: Array in [[15, false], [5, false], [5, true]]:
		_clean()
		var c := _in_prep(case[0], _store())
		c.ignite()
		_to_the_end(c)
		var tally := c.combat.tally.duplicate(true)
		_block_profile()
		c.finish_combat()
		eq(_store().profile().bestiary, {})
		if not case[1]:
			_unblock_profile()
		c = _resumed()
		var dueling := _bytes(SaveStore.RUN_FILE)
		for time in 1 if case[1] else 2:
			_win(c)
			c.finish_combat()
			if time == 0 and not case[1]:
				_check_kills([tally], str(case))
				_put_back(SaveStore.RUN_FILE, dueling)
				c = _resumed()
		if not case[1]:
			_check_kills([tally], str(case))
			continue
		_unblock_profile()
		c = _resumed()
		c.choose_card(c.state.offered[0])
		c.ignite()
		var fighting := _bytes(SaveStore.RUN_FILE)
		for time in 2:
			_to_the_end(c)
			var next := c.combat.tally.duplicate(true)
			c.finish_combat()
			_check_kills([tally, next], "%s, volta %d" % [case, time])
			_put_back(SaveStore.RUN_FILE, fighting)
			c = _resumed()


func _check_kills(tallies: Array, label: String) -> void:
	var expected := {}
	for tally: Dictionary in tallies:
		for id: StringName in tally:
			expected[id] = expected.get(id, 0) + tally[id].kills
	var bestiary: Dictionary = _store().profile().bestiary
	var kills := {}
	for id: StringName in bestiary:
		kills[id] = bestiary[id].kills
	eq(kills, expected, label)


## Chi lascia la partita a metà duello l'ha incontrata, ma non ha né vinto né perso. Nel silenzio nemmeno quello.
func test_abandoning() -> void:
	for on_disk: bool in [false, true]:
		for open: bool in [false, true]:
			_clean()
			var c := _in_duel(5, _store())
			if open:
				_open_eyes(c)
			else:
				c.combat.step()
			c.save_fight()
			if on_disk:
				c = RunController.new(_store())
			c.start(9)
			var known: Dictionary = _store().profile().nemesi
			eq([known.met, known.beaten, known.rematch], [[&"risepolto"] if open else [], [], []], "%s %s" % [on_disk, open])
			eq([c.state.duel, c.state.nemeses.round], [&"", 0])


## La notte e il duello non si toccano.
func test_with_a_night_in_between() -> void:
	var c := _in_duel(5, _store())
	_open_eyes(c)
	c.save_fight()
	var run := _bytes(SaveStore.RUN_FILE)
	c.start(3, 1)
	eq(_bytes(SaveStore.RUN_FILE), run)
	eq(c.resume(), true)
	ok(c.combat is Duel and c.combat.is_open())


## Se con valori nuovi il duello salvato non torna, si riparte dal suo inizio e non dal round.
func test_after_a_balance_change() -> void:
	var c := _in_duel(5, _store())
	_open_eyes(c)
	c.save_fight()
	var data := _store().load_run()
	data.hp = 1.0
	data.fight.tick = 60 + 95 * 20
	_store().save_run(data)
	c = _resumed()
	eq([c.combat is Duel, c.combat.tick, c.state.round], [true, 0, 5])


func test_impossible_values() -> void:
	var c := _in_duel(5, _store())
	var good := _store().load_run()
	for change: Array in [["duel", &"mostro"], ["duel", &"lungo"], ["phase", &"prep"], ["round", 6]]:
		var data := good.duplicate(true)
		data[change[0]] = change[1]
		_store().save_run(data)
		eq(RunController.new(_store()).resume(), false, str(change))
	for change: Array in [["rolls", [0.5]], ["rolls", [0.1, 0.2, 2.0]], ["rolls", [1, 2, 3]], ["rolls", ["a", "b", "c"]], ["bosses", -1],
			["rematch", ["x"]], ["beaten", [&"larva"]], ["round", 0], ["round", 9], ["round", -1], ["rolls", 3],
			["outcome", &"boh"], ["outcome", &"won"], ["tally", {3: {seen = 1, kills = 1}}], ["tally", {&"larva": {seen = 1}}],
			["tally", {&"larva": {seen = 1, kills = -1}}], ["tally", {&"lungo": {seen = 1, kills = 1}}]]:
		var data := good.duplicate(true)
		data.nemeses[change[0]] = change[1]
		_store().save_run(data)
		eq(RunController.new(_store()).resume(), false, str(change))
	_store().save_run(good)
	eq(_resumed().state.duel, c.state.duel)


## Le partite della 0.7.1 e di prima vanno avanti, senza Nemesi, e i loro boss contano.
func test_older_runs_go_on() -> void:
	Db.override("nemesi.regole.probabilita", 1)
	for name: String in ["versione_2_0.7.1_combattimento", "versione_2_0.6.1_combattimento", "versione_2_0.6.1_preparazione"]:
		_clean()
		_put_back(SaveStore.RUN_FILE, FileAccess.get_file_as_bytes("res://tests/salvataggi/%s.dat" % name))
		var c := _resumed()
		eq([c.state.round, c.state.nemeses], [10, Nemeses.empty_run()])
		c.ignite()
		_to_the_end(c)
		c.finish_combat()
		eq([c.state.phase, _store().profile().nemesi.bosses], [&"card", 1])
	Db.reset()


## Il profilo della 0.7.1 tiene tutto ciò che ha, e le Nemesi cominciano da zero.
func test_older_profile() -> void:
	_put_back(SaveStore.PROFILE_FILE, FileAccess.get_file_as_bytes("res://tests/salvataggi/profilo_0.7.1.dat"))
	var profile := _store().profile()
	eq(profile.nemesi, Nemeses.read({}))
	ok(profile.bestiary.size() > 3)
	_store().save_profile(profile)
	eq(_store().profile(), profile)


func test_damaged_profile() -> void:
	var store := _store()
	for value: Variant in [3, [], {met = 4, bosses = -2}, {met = ["lungo", &"larva", 3], bosses = 1.5, counted = {seed = 1}}]:
		store.save_profile({nemesi = value})
		eq(store.profile().nemesi, Nemeses.read({}), str(value))


# --- Suggerimenti, artefatti e prove ---

func _hints(c: RunController, seconds: float) -> Array:
	var result: Array = []
	while c.combat.t < seconds:
		c.combat.step()
		var hint: StringName = c.combat.hint()
		if result.is_empty() or result[-1][0] != hint:
			result.append([hint, snappedf(c.combat.t, 0.1)])
	return result


func test_hints() -> void:
	_make_harmless()
	var c := _in_duel(5, _store())
	eq([c.combat.hint(), c.combat.hints_shown()], [&"", []])
	eq(_hints(c, 47.0), [[&"", 0.0], [&"primo", 3.0], [&"", 9.0], [&"chiaro", 20.0], [&"", 26.0], [&"chiaro", 40.0], [&"", 46.0]])
	eq(c.combat.hints_shown(), [&"primo", &"chiaro"])
	(c.combat as Duel).succeed()
	eq(_hints(c, 67.0), [[&"", 47.1]], "riuscito una volta, basta")
	eq(c.combat.hints_shown(), [&"primo", &"chiaro"], "in pausa si rilegge ancora")
	c = _in_duel(5, _store())
	_open_eyes(c)
	(c.combat as Duel).succeed()
	_hints(c, 30.0)
	eq(c.combat.hints_shown(), [&"primo"])
	# Battuta una volta, resta solo il primo.
	c = _in_duel(5, _store())
	c.state.nemeses.beaten = [&"risepolto"] as Array[StringName]
	eq(_hints(c, 47.0), [[&"", 0.0], [&"primo", 3.0], [&"", 9.0]])
	eq(c.combat.hints_shown(), [&"primo"])
	Db.reset()


func test_data() -> void:
	eq(Db.validate(), PackedStringArray())
	Db.override("nemesi.lungo.eroe", "becchino")
	eq(Array(Db.validate()), ["nemesi: becchino ne ha più di una", "nemesi: guardiano deve averne una"])
	Db.override("nemesi.regole.olio", 1.5)
	eq(Db.validate().size(), 3)
	Db.reset()


func test_texts() -> void:
	for id in Db.nemesis_ids():
		eq(Db.creature_path(id), "nemesi.%s" % id)
		for field: String in ["nome", "suggerimento", "suggerimento.chiaro"]:
			ok(Db.text("nemesi.%s.%s" % [id, field]) != "", id)


## L'artefatto si usa una volta per round, e il duello è lo stesso round.
func test_artifact_once_per_round() -> void:
	for used: bool in [false, true]:
		var c := _in_prep(5, _store())
		c.state.artifact = &"catrame"
		c.ignite()
		_to_the_end(c)
		c.state.hp = 40.0
		c.combat.artifact_used = used
		c.finish_combat()
		_open_eyes(c)
		eq(c.use_artifact(), not used)
		c.save_fight()
		eq(_resumed().combat.artifact_used, true)


func test_skip_to_duel() -> void:
	for number: int in [1, 5, 13]:
		var c := RunController.new()
		c.start(4)
		eq(c.skip_to_duel(), false)
		c.choose_order(ORDER)
		c.choose_card(c.state.offered[0])
		c.state.round = number
		eq(c.skip_to_duel(), true)
		eq([c.combat is Duel, c.state.phase], [true, &"combat"])
		_win(c)
		c.finish_combat()
		eq(c.state.round, number + 1)


## Partite intere chiuse e riprese in momenti a caso, con la Nemesi in ogni blocco: finiscono tutte, come quelle mai
## chiuse, e ogni duello si conta una volta.
func test_whole_games() -> void:
	for number in 3:
		var ends: Array = []
		for reopening: bool in [false, true]:
			_clean()
			ends.append(_whole_game(number, reopening))
		eq(ends[0], ends[1], "partita %d" % number)


func _whole_game(number: int, reopening: bool) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var c := RunController.new(_store())
	c.start(100 + number)
	var teams := Nights.teams(0).filter(func(team: Array) -> bool: return not team.any(Db.is_late))
	c.choose_order(Array(teams[number * 5 % teams.size()], TYPE_STRING_NAME, "", null))
	c.state.nemeses.rolls = [NEVER, NEVER, NEVER]
	c.state.nemeses.rolls[number % 3] = HERE
	# Una squadra forte: qui conta come si passa da un round all'altro.
	for id: StringName in c.state.upgrades:
		c.state.upgrades[id] = 5
	var duels := 0
	while c.state.phase not in [&"won", &"lost"]:
		if c.state.phase == &"card":
			c.choose_card(c.state.offered[0])
		c.choose_artifact(&"")
		if c.state.phase == &"prep":
			c.state.hp = c.state.max_hp()
			c.ignite()
		var close_at := rng.randi_range(1, 900)
		while not c.combat.finished:
			c.combat.step()
			c.check_achievements()
			if reopening and c.combat.tick % close_at == 0 and not c.combat.finished:
				c.save_fight()
				c = _resumed()
		duels += int(c.combat is Duel)
		c.finish_combat()
		if reopening and c.state.phase not in [&"won", &"lost"]:
			c = _resumed()
	var profile := _store().profile()
	ok(duels <= 1)
	eq(profile.nemesi.met.size(), duels)
	eq(_store().history().size(), 1)
	return [c.state.to_dict(), duels, profile]
