extends TestCase
## Salvataggi, profilo e storico. Tutto finisce in una cartella temporanea.

## Partite scritte dalla 0.2, che aveva altre regole per la luce.
const OLD_SAVES := "res://tests/salvataggi/versione_1_%s.dat"
## Partite scritte dalla 0.3 prima degli Occhi rimborsati, con seme 11: a metà del round 10, con un acquisto
## della Veggente fatto dopo "Accendi", e la stessa alla scelta della carta dopo quel round.
const LAST_SAVES := "res://tests/salvataggi/versione_2_%s.dat"
const OLD_RUNS: Array[String] = ["ordine", "carta", "preparazione", "combattimento", "acquisti", "occhi"]

const NO_ACHIEVEMENTS := {
	done = {}, last_heroes = [] as Array[StringName], full_bars = [] as Array[StringName],
}
const EMPTY_PROFILE := {
	bestiary = {}, counted = {}, counted_night = {}, counted_map = {}, achievements = NO_ACHIEVEMENTS,
	nemesi = {met = [], beaten = [], rematch = [], bosses = 0, counted = {}, theme = {}, read = {}, looks = []},
	veglia = {theme = 0, done = 0, best = 0, light = true, counted = -1},
	campagna = {vinte = {normale = {}, esperto = {}}, sconfitte = {}, lette = {}, finita = -1, ossa = false, dette = [] as Array[StringName]}, settings = {}, tutorial_seen = false,
	mappe = {done = {}, last = {seed = -1, fresh = []}},
	mare = {wins = [], last = -1},
}


func test_run_roundtrip() -> void:
	var store := SaveStore.new(temp_dir())
	eq(store.load_run(), {}, "nessuna partita")
	eq(store.last_error, "", "un file che manca non è un errore")
	var saved := RunState.new_run(0x7123456789ABCDEF).to_dict()
	store.save_run(saved)
	eq(SaveStore.new(temp_dir()).load_run(), saved)
	saved.oil = 77
	store.save_run(saved)
	eq(store.load_run().oil, 77, "il secondo salvataggio sostituisce il primo")
	eq(DirAccess.get_files_at(temp_dir()), PackedStringArray([SaveStore.RUN_FILE]), "nessun file temporaneo")
	store.clear_run()
	eq(store.load_run(), {})
	eq(store.last_error, "")
	store.clear_run()


func test_file_has_version() -> void:
	SaveStore.new(temp_dir()).save_run(RunState.new_run(1).to_dict())
	var file := FileAccess.open(_path(SaveStore.RUN_FILE), FileAccess.READ)
	eq(file.get_var().version, 2)
	SaveStore.new(temp_dir()).save_profile({})
	file = FileAccess.open(_path(SaveStore.PROFILE_FILE), FileAccess.READ)
	eq(file.get_var().version, 1, "il profilo di prima si legge ancora")


## Un'interruzione durante la scrittura lascia solo un temporaneo a metà.
func test_interrupted_write_keeps_old_save() -> void:
	var store := SaveStore.new(temp_dir())
	var saved := RunState.new_run(1).to_dict()
	store.save_run(saved)
	_write_bytes(SaveStore.RUN_FILE + SaveStore.TEMP_SUFFIX, PackedByteArray([1, 2, 3]))
	eq(store.load_run(), saved)
	saved.oil = 5
	store.save_run(saved)
	eq(store.load_run().oil, 5)


## Disco pieno: il temporaneo resta vuoto o a metà senza che Godot segnali nulla.
func test_incomplete_temp_keeps_old_save() -> void:
	expect_error("scrittura incompleta")
	var store := SaveStore.new(temp_dir())
	var saved := RunState.new_run(1).to_dict()
	store.save_run(saved)
	var content := {version = SaveStore.VERSIONS[SaveStore.RUN_FILE], data = RunState.new_run(2).to_dict()}
	var bytes := _packed(content)
	var altered := bytes.duplicate()
	altered[-1] ^= 1
	var cases := {
		"vuoto": PackedByteArray(),
		"solo la lunghezza": bytes.slice(0, SaveStore.LENGTH_BYTES),
		"troncato": bytes.slice(0, bytes.size() - 1),
		"alterato": altered,
	}
	for label: String in cases:
		_write_bytes(SaveStore.RUN_FILE + SaveStore.TEMP_SUFFIX, cases[label])
		eq(store._replace(SaveStore.RUN_FILE, content), false, label)
		eq(store.load_run(), saved, label + ": resta il salvataggio di prima")
		eq(DirAccess.get_files_at(temp_dir()), PackedStringArray([SaveStore.RUN_FILE]), label + ": temporaneo cancellato")
	_write_bytes(SaveStore.RUN_FILE + SaveStore.TEMP_SUFFIX, bytes)
	eq(store._replace(SaveStore.RUN_FILE, content), true, "completo")
	eq(store.load_run(), content.data)


func test_corrupt_save() -> void:
	var good := RunState.new_run(1).to_dict()
	var store := SaveStore.new(temp_dir())
	store.save_run(good)
	var bytes := FileAccess.get_file_as_bytes(_path(SaveStore.RUN_FILE))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var noise := PackedByteArray()
	for i in 400:
		noise.append(rng.randi_range(0, 255))
	var cases := {
		"vuoto": PackedByteArray(),
		"tre byte": bytes.slice(0, 3),
		"troncato": bytes.slice(0, bytes.size() - 7),
		"a metà": bytes.slice(0, bytes.size() / 2),
		"casuale": noise,
		"version 99": _packed({version = 99, data = good}),
		"senza version": _packed({data = good}),
		"version 0": _packed({version = 0, data = good}),
		"version di un altro tipo": _packed({version = "2", data = good}),
		"version con la virgola": _packed({version = 2.0, data = good}),
		"non un dizionario": _packed([1, 2]),
		"senza dati": _packed({version = 2}),
		"dati di un altro tipo": _packed({version = 2, data = "partita"}),
	}
	var missing := good.duplicate(true)
	missing.erase(&"debt_rounds")
	cases["campo mancante"] = _packed({version = 2, data = missing})
	var wrong := good.duplicate(true)
	wrong.oil = "tanto"
	cases["campo di un altro tipo"] = _packed({version = 2, data = wrong})
	var untyped := good.duplicate(true)
	untyped.cards = [1]
	cases["elenco di un altro tipo"] = _packed({version = 2, data = untyped})
	var no_upgrade := good.duplicate(true)
	no_upgrade.upgrades.erase(&"mura")
	cases["potenziamento mancante"] = _packed({version = 2, data = no_upgrade})
	for label: String in cases:
		_write_bytes(SaveStore.RUN_FILE, cases[label])
		eq(store.load_run(), {}, label)
		ok(not store.last_error.is_empty(), label + ": nessun avviso")
		eq(store.run_outdated, false, label + ": non è una partita vecchia")
		eq(RunController.new(store).resume(), false, label)
	var c := RunController.new(store)
	c.start(3)
	eq(store.load_run(), c.state.to_dict(), "si può iniziare una partita nuova")
	eq(store.last_error, "")


## Partite vere salvate dalla 0.2, in ogni fase: non si continuano, ma non sono un guasto.
func test_runs_of_the_previous_version() -> void:
	var profile := {
		bestiary = {&"naufrago": {seen = 4, kills = 2, read = 1}}, counted = {}, counted_night = {}, counted_map = {},
		mappe = Maps.read({}), mare = SeaMood.read({}), achievements = NO_ACHIEVEMENTS, nemesi = Nemeses.read({}), veglia = Vigil.read({}), campagna = Campaign.read({}),
		settings = {volume = 0.5}, tutorial_seen = true,
	}
	for name: String in OLD_RUNS:
		var store := SaveStore.new(temp_dir())
		store.save_profile(profile)
		_write_bytes(SaveStore.RUN_FILE, FileAccess.get_file_as_bytes(OLD_SAVES % name))
		eq(store.load_run(), {}, name)
		eq([store.run_outdated, store.last_error], [true, ""], name)
		eq(store.profile(), profile, "%s: il profilo resta" % name)
		var c := RunController.new(store)
		eq(c.resume(), false, name)
		c.start(3)
		eq(store.load_run(), c.state.to_dict(), "%s: se ne comincia un'altra" % name)
		eq([store.run_outdated, store.last_error], [false, ""], name)
	var store := SaveStore.new(temp_dir())
	_write_bytes(SaveStore.RUN_FILE, FileAccess.get_file_as_bytes(OLD_SAVES % OLD_RUNS[0]))
	store.load_run()
	store.clear_run()
	eq(store.load_run(), {})
	eq(store.run_outdated, false, "cancellata, non c'è più niente da dire")


## Una partita della 0.3 a metà combattimento riprende, e gli Occhi spesi tornano ai prezzi nuovi.
func test_fight_of_the_0_3_goes_on() -> void:
	# Le ondate con cui la partita è stata salvata: con quelle di adesso ripartirebbe da "Accendi".
	Db.override("regole.nemici.crescita_salute.libera", 0.105)
	Db.override("regole.mare.per_punto", 0.0)
	Db.override("regole.composizione.per_round.libera", 1.4)
	Db.override("personaggi.veggente.danno", 22)
	_write_bytes(SaveStore.RUN_FILE, FileAccess.get_file_as_bytes(LAST_SAVES % "combattimento"))
	var store := SaveStore.new(temp_dir())
	var c := RunController.new(store)
	eq(c.resume(), true, store.last_error)
	eq([c.state.phase, c.state.round, c.combat.tick, c.state.hp], [&"combat", 10, 295, 170.0])
	eq(Db.hero_upgrades_of(&"veggente").map(func(id: StringName) -> int: return c.state.hero_upgrades[id]), [2, 1, 1])
	# Ne restavano 5: l'acquisto rifatto adesso costa 50 e non 65. Il boss, che allora a questo punto era già morto, dalla
	# 0.9 è ancora vivo: mancano i suoi Occhi e quelli di chi non si è fatto in tempo a uccidere.
	eq(c.state.eyes, 9)
	eq(c.state.eyes_back, 0)
	while not c.combat.finished:
		c.combat.step()
	var left := c.state.eyes
	eq(c.finish_combat(), true)
	eq([c.state.phase, c.state.round], [&"card", 11])
	eq([c.state.eyes_back, c.state.eyes], [110, left + 110])
	c = RunController.new(SaveStore.new(temp_dir()))
	eq(c.resume(), true)
	eq([c.state.eyes_back, c.state.eyes], [110, left + 110], "salvata di nuovo")
	Db.reset()


## Alla scelta della carta la 0.3 aveva già tolto i potenziamenti senza rendere nulla: non si dice il contrario.
func test_card_choice_of_the_0_3_goes_on() -> void:
	_write_bytes(SaveStore.RUN_FILE, FileAccess.get_file_as_bytes(LAST_SAVES % "carta"))
	var c := RunController.new(SaveStore.new(temp_dir()))
	eq(c.resume(), true)
	eq([c.state.phase, c.state.round, c.state.eyes, c.state.eyes_back], [&"card", 11, 25, 0])
	eq(c.choose_card(c.state.offered[0]), true)


## Tipi giusti e valori che una partita non può avere.
func test_impossible_values() -> void:
	var good := RunState.new_run(1)
	good.phase = &"prep"
	good.char_order.assign([&"becchino", &"veggente", &"guardiano"])
	# Valori al limite, ma possibili.
	var allowed := {
		phase = [&"combat"], round = [1, 15], hp = [0.5], oil = [0],
		light_mode = [&"stretta", &"media", &"larga"],
		upgrades = [_with(good.upgrades, &"lente", 5)], growth = [_with(good.growth, &"veggente", 1.0)],
		cards = [_names([&"debito"])], char_card = [&"presagio"],
		eyes = [0, 400], eyes_back = [0, 480], hero_upgrades = [_with(good.hero_upgrades, &"pala_affilata", 3)],
		stats = [_with(good.stats, "upgrades_bought", [&"mura", &"pala_affilata"])],
	}
	var rejected := {
		phase = [&"", &"pausa"], round = [0, 16, -3], hp = [0.0, -5.0, NAN, INF], oil = [-1],
		light_mode = [&"", &"enorme", "larga", 5.0],
		char_order = [_names([]), _names([&"becchino", &"veggente"]), _names([&"becchino", &"veggente", &"veggente"]),
				_names([&"becchino", &"veggente", &"banco"]),
				_names([&"becchino", &"veggente", &"guardiano", &"becchino"])],
		boss_order = [_names([]), _names([&"banco", &"banco", &"soffio"]), _names([&"banco", &"soffio", &"larva"])],
		cards = [_names([&"debito", &"asso"])], char_card = [&"asso"], seen_cards = [_names([&"asso"])],
		offered = [_names([&"asso"])],
		upgrades = [_with(good.upgrades, &"mura", 6), _with(good.upgrades, &"mura", -1),
				_with(good.upgrades, &"mura", 1.5), _with(good.upgrades, &"mura", "due")],
		eyes = [-1, 2.5, "tanti"], eyes_back = [-1, 2.5, "tanti"],
		hero_upgrades = [_with(good.hero_upgrades, &"pala_affilata", 4), _with(good.hero_upgrades, &"pala_affilata", -1),
				_with(good.hero_upgrades, &"pala_affilata", 1.0), _with(good.hero_upgrades, &"memoria", 1),
				_with(good.hero_upgrades, &"mura", 1), {}, {&"pala_affilata": 1}],
		growth = [_with(good.growth, &"becchino", 1.1), _with(good.growth, &"becchino", -0.1),
				_with(good.growth, &"becchino", NAN), _with(good.growth, &"becchino", "piena")],
		stats = [_with(good.stats, "cards_taken", [&"asso"]), _with(good.stats, "cards_taken", [7]),
				_with(good.stats, "damage_by_char", {&"becchino": INF}), _with(good.stats, "damage_by_char", 3),
				_with(good.stats, "kill_times", {1: [2.0, NAN]})] + _broken_stats(good.stats),
	}
	var store := SaveStore.new(temp_dir())
	for cases: Dictionary in [allowed, rejected]:
		for field: String in cases:
			for value: Variant in cases[field]:
				var data := good.to_dict()
				data[StringName(field)] = value
				store.save_run(data)
				var label := "%s = %s" % [field, value]
				eq(store.load_run().is_empty(), cases == rejected, label)
				eq(store.last_error.is_empty(), cases == allowed, label)
	var ordering := RunState.new_run(1).to_dict()
	store.save_run(ordering)
	eq(store.load_run(), ordering, "prima della scelta l'ordine è vuoto")
	ordering.hero_upgrades[&"pala_affilata"] = 1
	store.save_run(ordering)
	eq(store.load_run(), {}, "senza ordine non combatte nessuno")
	var choosing := good.to_dict()
	choosing.phase = &"card"
	store.save_run(choosing)
	eq(store.load_run(), {}, "senza proposte la scelta della carta non finirebbe mai")
	eq(store.last_error, "offered: valore impossibile")
	choosing.offered = _names([&"presagio", &"epitaffio", &"debito"])
	store.save_run(choosing)
	eq(store.load_run(), choosing, "scelta della carta")
	for field: StringName in [&"eyes", &"hero_upgrades", &"light_mode"]:
		var broken := good.to_dict()
		broken.erase(field)
		store.save_run(broken)
		eq(store.load_run(), {}, "manca %s" % field)


## Le statistiche rovinate si scoprono prima di rifare il combattimento, che ci scrive sopra.
func test_broken_stats_during_a_fight() -> void:
	var store := SaveStore.new(temp_dir())
	var c := RunController.new(store)
	c.start(4)
	c.choose_order(_names([&"becchino", &"veggente", &"guardiano"]))
	c.choose_card(c.state.offered[0])
	c.ignite()
	while c.state.stats.kill_times.is_empty() and not c.combat.finished:
		c.combat.step()
	c.save_fight()
	var good := store.load_run()
	ok(good.fight.tick > 0)
	good.oil = 100
	good.fight.purchases = [{tick = 1, id = &"sale"}]
	store.save_run(good)
	eq(store.load_run(), good, "senza guasti si legge")
	for stats: Dictionary in _broken_stats(good.stats):
		store.save_run(_with(good, &"stats", stats))
		eq(store.load_run(), {}, str(stats))
		eq(store.last_error, "stats: valore impossibile", str(stats))


## "Continua" usa il combattimento già rifatto per la verifica, una volta sola.
func test_resume_reuses_the_checked_fight() -> void:
	var store := SaveStore.new(temp_dir())
	var c := RunController.new(store)
	c.start(4)
	c.choose_order(_names([&"becchino", &"veggente", &"guardiano"]))
	c.choose_card(c.state.offered[0])
	c.ignite()
	for i in 100:
		c.combat.step()
	c.save_fight()
	store = SaveStore.new(temp_dir())
	# Il menu legge la partita per proporre "Continua".
	var saved := store.load_run()
	var checked: RunController = store._rebuilt.get(SaveStore.RUN_FILE)
	ok(checked != null)
	eq(store.load_run(), saved)
	eq(store.load_run(true), {}, "leggere l'altra non la tocca")
	ok(store._rebuilt[SaveStore.RUN_FILE] == checked, "lo stesso file non si rifà")
	c = RunController.new(store)
	eq(c.resume(), true)
	ok(checked != null and c.combat == checked.combat, "il combattimento è quello della verifica")
	ok(c.combat.state == c.state)
	eq(c.combat.tick, 100)
	c.combat.step()
	var again := RunController.new(store)
	eq(again.resume(), true)
	ok(again.combat != c.combat, "ognuno il suo")
	eq(again.combat.tick, 100, "si riparte dal salvataggio")
	# Un salvataggio diverso si verifica da capo.
	store.load_run()
	c.save_fight()
	again = RunController.new(store)
	eq(again.resume(), true)
	eq(again.combat.tick, 101)
	eq(again.buy(&"riserva", 0), true, "si può continuare a comprare")
	eq(store.load_run().fight, {tick = 101, purchases = [{tick = 101, id = &"riserva"}]})


## Lunghezza giusta e contenuto illeggibile: Godot registra due errori, il gioco va avanti.
func test_corrupt_content() -> void:
	expect_error("ERR_INVALID_DATA")
	expect_error("Error when trying to encode Variant")
	var store := SaveStore.new(temp_dir())
	_write_bytes(SaveStore.RUN_FILE, PackedByteArray([8, 0, 0, 0, 255, 255, 255, 255, 1, 2, 3, 4]))
	eq(store.load_run(), {})
	ok(not store.last_error.is_empty())


func test_profile() -> void:
	var store := SaveStore.new(temp_dir())
	eq(store.profile(), EMPTY_PROFILE)
	var profile := {
		bestiary = {&"naufrago": {seen = 4, kills = 2, read = 1}},
		counted = {seed = 7, round = 3, discovered = [&"naufrago"]},
		counted_night = {seed = 8, round = 2, discovered = []},
		counted_map = {seed = 9, round = 3, discovered = []},
		mappe = {done = {luce_falsa = [&"vinci", &"pesanti"]}, last = {seed = 9, fresh = [&"pesanti"]}},
		mare = {wins = [[&"becchino", &"veggente", &"cieco"] as Array[StringName]], last = 7},
		achievements = {
			done = {&"alba": {seed = 7, read = true}}, last_heroes = [&"veggente"] as Array[StringName],
			full_bars = [&"becchino", &"guardiano"] as Array[StringName],
		},
		veglia = {theme = 2, done = 3, best = 41, light = false, counted = 9},
		nemesi = {met = [&"lungo", &"scucito"], beaten = [&"scucito"], rematch = [&"lungo"], bosses = 12, counted = {seed = 7, round = 5},
			theme = {seed = 7, number = 3}, read = {&"scucito": 2}, looks = [&"cerusico"]},
		campagna = {vinte = {normale = {1: false, 2: true}, esperto = {4: false}}, sconfitte = {3: 2}, lette = {1: [&"prima", &"dopo"]}, finita = 8, ossa = false, dette = [&"esperto"] as Array[StringName]},
		settings = {volume = 0.5},
		tutorial_seen = true,
	}
	store.save_profile(profile)
	eq(SaveStore.new(temp_dir()).profile(), profile)


func test_corrupt_profile() -> void:
	var store := SaveStore.new(temp_dir())
	for bytes: PackedByteArray in [PackedByteArray(), PackedByteArray([9, 9, 9, 9, 9]),
			_packed({version = 1, data = {diary = 3, settings = [], tutorial_seen = "sì"}}), _packed({version = 1, data = 3})]:
		_write_bytes(SaveStore.PROFILE_FILE, bytes)
		eq(store.profile(), EMPTY_PROFILE)
		eq(store.last_error, "", "last_error riguarda solo la partita")


func test_history_keeps_50() -> void:
	var store := SaveStore.new(temp_dir())
	eq(store.history(), [])
	for i in 53:
		store.append_history({number = i})
	var numbers := SaveStore.new(temp_dir()).history().map(func(e: Dictionary) -> int: return e.number)
	eq(numbers, range(3, 53))


## Statistiche con un guasto ciascuna, a ogni profondità.
func _broken_stats(good: Dictionary) -> Array:
	var broken := {
		"damage_by_char": [{&"asso": 1.0}, {&"becchino": "tanto"}, {&"becchino": -1.0}, {"becchino": 1.0}, {3: 1.0},
				Dictionary({}, TYPE_STRING_NAME, &"", null, TYPE_STRING, &"", null)],
		"damage_to_tower_by_enemy": [{&"asso": 1.0}, {&"naufrago": []}, {&"naufrago": -1.0}],
		"kill_times": [{1: "mai"}, {1: 2.0}, {1: ["presto"]}, {1: [-1.0]}, {"uno": [1.0]}, {0: [1.0]}, {16: [1.0]},
				{1: Array([], TYPE_STRING, &"", null)}],
		"upgrades_bought": [[&"asso"], [7], Array([], TYPE_INT, &"", null)],
		"cards_taken": [Array([], TYPE_INT, &"", null)],
	}
	var result: Array = []
	for key: String in broken:
		for value: Variant in broken[key]:
			result.append(_with(good, key, value))
	return result


func _names(ids: Array) -> Array[StringName]:
	return Array(ids, TYPE_STRING_NAME, &"", null)


## Una copia di `source` con un valore cambiato.
func _with(source: Dictionary, key: Variant, value: Variant) -> Dictionary:
	var copy := source.duplicate(true)
	copy[key] = value
	return copy


func _path(file: String) -> String:
	return temp_dir().path_join(file)


## I byte che store_var scriverebbe: lunghezza e contenuto.
func _packed(value: Variant) -> PackedByteArray:
	var content := var_to_bytes(value)
	var bytes := PackedByteArray([0, 0, 0, 0])
	bytes.encode_u32(0, content.size())
	bytes.append_array(content)
	return bytes


func _write_bytes(file: String, bytes: PackedByteArray) -> void:
	FileAccess.open(_path(file), FileAccess.WRITE).store_buffer(bytes)
